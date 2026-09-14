//(Fungsi: Proses Check-in, Canvas Watermark, Upload MinIO & History)

const db = require('../config/database');
const { s3Client, bucketName, publicDomain } = require('../config/s3');
const { PutObjectCommand } = require('@aws-sdk/client-s3');
const { sanitizeFileName } = require('../utils/helpers');
const sharp = require('sharp');
const { createCanvas } = require('@napi-rs/canvas');

const checkIn = async (req, res) => {
  const { user_id, latitude, longitude, distance_meters, device_id } = req.body;

  if (!req.file) {
    return res.status(400).json({ success: false, message: 'Foto selfie bukti kehadiran wajib disertakan.' });
  }

  const distanceVal = parseFloat(distance_meters || '0');
  if (distanceVal > 120.0) {
    return res.status(400).json({
      success: false,
      message: `Absen Tertolak! Posisi Anda ${Math.round(distanceVal)}m di luar radius SMKN 74 Jakarta.`,
    });
  }

  const now = new Date();
  const today = now.toISOString().split('T')[0];
  const timeString = now.toTimeString().split(' ')[0];
  const currentHour = now.getHours();

  try {
    const [userRows] = await db.query('SELECT id, name, nis_nip FROM users WHERE TRIM(CAST(id AS CHAR)) = TRIM(?)', [user_id]);
    if (userRows.length === 0) return res.status(404).json({ success: false, message: 'QR Code / User Tidak Valid!' });

    const student = userRows[0];
    if (currentHour >= 16) return res.status(400).json({ success: false, message: 'Sesi absensi hari ini ditutup.' });

    const [existing] = await db.query('SELECT id FROM attendances WHERE user_id = ? AND date = ?', [user_id, today]);
    if (existing.length > 0) return res.status(400).json({ success: false, message: `Siswa an. ${student.name} sudah absen hari ini.` });

    // Watermark Process
    const dayName = now.toLocaleDateString('id-ID', { weekday: 'long' });
    const dateFormatted = now.toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' });
    const timeFormatted = now.toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit', second: '2-digit' }).replace(/\./g, ':');
    const dayTimeText = `${dayName}, ${dateFormatted} ${timeFormatted}`;

    const latVal = latitude ? parseFloat(latitude).toFixed(6) : '0.000000';
    const longVal = longitude ? parseFloat(longitude).toFixed(6) : '0.000000';

    const rotatedImageBuffer = await sharp(req.file.buffer).rotate().toBuffer();
    const metadata = await sharp(rotatedImageBuffer).metadata();
    const width = metadata.width || 1080;
    const height = metadata.height || 1920;

    const fontSizeTitle = Math.round(width * 0.035);
    const fontSizeSub = Math.round(width * 0.026);
    const padding = Math.round(width * 0.025);

    const line1 = `${student.name} (${student.nis_nip})`;
    const line2 = dayTimeText;
    const line3 = `Lat: ${latVal} | Long: ${longVal}`;

    const boxWidth = Math.round(width * 0.62);
    const boxHeight = Math.round(fontSizeTitle + fontSizeSub * 2 + padding * 3);

    const canvas = createCanvas(boxWidth, boxHeight);
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = 'rgba(0, 0, 0, 0.72)';
    ctx.fillRect(0, 0, boxWidth, boxHeight);
    ctx.fillStyle = '#FFFFFF';
    ctx.textAlign = 'left';

    ctx.font = `bold ${fontSizeTitle}px sans-serif`;
    ctx.fillText(line1, padding, padding + fontSizeTitle);
    ctx.font = `bold ${fontSizeSub}px sans-serif`;
    ctx.fillText(line2, padding, padding + fontSizeTitle + fontSizeSub + 8);
    ctx.fillText(line3, padding, padding + fontSizeTitle + fontSizeSub * 2 + 16);

    const bannerBuffer = await canvas.toBuffer('image/png');
    const processedBuffer = await sharp(rotatedImageBuffer)
      .composite([{ input: bannerBuffer, top: height - boxHeight - padding, left: padding }])
      .jpeg({ quality: 85 })
      .toBuffer();

    const safeOriginalName = sanitizeFileName(req.file.originalname || 'selfie.jpg');
    const fileName = `selfies/selfie-${Date.now()}-${safeOriginalName}`;

    await s3Client.send(new PutObjectCommand({
      Bucket: bucketName,
      Key: fileName,
      Body: processedBuffer,
      ContentType: 'image/jpeg',
    }));

    const selfie_path = `${publicDomain}/${bucketName}/${fileName}`;

    await db.query(`
      INSERT INTO attendances (user_id, date, check_in_time, status, latitude, longitude, distance_meters, device_id, selfie_path)
      VALUES (?, ?, ?, 'hadir', ?, ?, ?, ?, ?)
    `, [user_id, today, timeString, latitude, longitude, distanceVal, device_id || 'SCANNER_APP', selfie_path]);

    res.json({
      success: true,
      message: `Absensi Berhasil! Siswa ${student.name} dicatat HADIR.`,
      student_name: student.name,
      selfie_url: selfie_path,
    });
  } catch (error) {
    console.error('❌ Error Check-in Watermark:', error);
    res.status(500).json({ success: false, message: `Gagal Unggah Selfie: ${error.message}` });
  }
};

const getHistory = async (req, res) => {
  const { user_id } = req.params;
  try {
    const query = `
      SELECT a.id, a.user_id, u.nis_nip AS nisn, u.name AS student_name,
      COALESCE(c.name, 'XII RPL 1') AS class_name,
      'Rekayasa Perangkat Lunak' AS major_name, 'SMKN 74 Jakarta' AS school_name,
      DATE_FORMAT(a.date, '%d-%m-%Y') AS formatted_date,
      a.check_in_time, a.status, a.distance_meters, a.selfie_path
      FROM attendances a
      JOIN users u ON a.user_id = u.id
      LEFT JOIN classes c ON u.class_id = c.id
      WHERE a.user_id = ?
      ORDER BY a.date DESC, a.check_in_time DESC
    `;
    const [rows] = await db.query(query, [user_id]);
    res.json({ success: true, data: rows });
  } catch (error) {
    console.error('❌ Error History:', error);
    res.status(500).json({ success: false, message: error.message });
  }
};

module.exports = { checkIn, getHistory };