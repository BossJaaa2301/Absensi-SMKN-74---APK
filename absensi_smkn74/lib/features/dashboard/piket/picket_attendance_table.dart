import 'package:flutter/material.dart';

class PicketAttendanceTable extends StatelessWidget {
  final String selectedClass;
  final String formattedDate;
  final String periodType;
  final List<Map<String, dynamic>> listByClass;

  const PicketAttendanceTable({
    super.key,
    required this.selectedClass,
    required this.formattedDate,
    required this.periodType,
    required this.listByClass,
  });

  @override
  Widget build(BuildContext context) {
    final isDaily = periodType == 'harian';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(11),
                topRight: Radius.circular(11),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Kelas: $selectedClass',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Periode: $formattedDate',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: Colors.cyanAccent,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            color: Colors.grey.shade100,
            child: Row(
              children: isDaily
                  ? const [
                      SizedBox(
                        width: 30,
                        child: Text(
                          'No',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Nama Siswa',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 86,
                        child: Text(
                          'Status',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ]
                  : const [
                      SizedBox(
                        width: 30,
                        child: Text(
                          'No',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Nama Siswa',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'NIS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _PeriodHeaderCell(label: 'Hadir', width: 35),
                      _PeriodHeaderCell(label: 'Izin', width: 30),
                      _PeriodHeaderCell(label: 'Sakit', width: 34),
                      _PeriodHeaderCell(label: 'Alfa', width: 32),
                    ],
            ),
          ),
          const Divider(height: 1),
          if (listByClass.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Tidak ada data siswa pada kelas ini.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: listByClass.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = listByClass[index];
                if (isDaily) return _buildDailyRow(item, index);
                return _buildPeriodRow(item, index);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildDailyRow(Map<String, dynamic> item, int index) {
    final status = item['status']?.toString().toLowerCase() ?? '';
    final statusColor = _statusColor(status);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['student_name']?.toString() ?? 'Siswa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'NIS: ${item['nis_nip']?.toString() ?? '-'}',
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Container(
                width: 86,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _formatStatus(status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30, top: 7),
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _detailText(
                  'Masuk',
                  item['jam_masuk'] ?? item['check_in_time'],
                ),
                _detailText(
                  'Keluar',
                  item['jam_keluar'] ?? item['check_out_time'],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30, top: 4),
            child: Text(
              'Keterangan: ${_displayValue(item['keterangan'] ?? item['notes'])}',
              style: const TextStyle(fontSize: 10, color: Colors.blueGrey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodRow(Map<String, dynamic> item, int index) {
    final hadir = _toInt(item['h']);
    final izin = _toInt(item['i']);
    final sakit = _toInt(item['s']);
    final alfa = _toInt(item['a']);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text('${index + 1}', style: const TextStyle(fontSize: 11)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              item['student_name']?.toString() ?? 'Siswa',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item['nis_nip']?.toString() ?? '-',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10),
            ),
          ),
          _PeriodValueCell(value: hadir, color: Colors.green, width: 35),
          _PeriodValueCell(value: izin, color: Colors.blue, width: 30),
          _PeriodValueCell(value: sakit, color: Colors.orange, width: 34),
          _PeriodValueCell(value: alfa, color: Colors.red, width: 32),
        ],
      ),
    );
  }

  Widget _detailText(String label, dynamic value) => Text(
    '$label: ${_displayValue(value)}',
    style: const TextStyle(fontSize: 10, color: Colors.blueGrey),
  );

  int _toInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

  String _displayValue(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text == '-' ? '-' : text;
  }

  String _formatStatus(String status) {
    if (status == 'alpha' || status == 'alfa') return 'Alfa';
    if (status.isEmpty || status == '-') return 'Belum Absen';
    return status[0].toUpperCase() + status.substring(1);
  }

  Color _statusColor(String status) {
    if (status == 'hadir') return Colors.green;
    if (status == 'izin') return Colors.blue;
    if (status == 'sakit') return Colors.orange;
    if (status == 'alfa' || status == 'alpha') return Colors.red;
    return Colors.blueGrey;
  }
}

class _PeriodHeaderCell extends StatelessWidget {
  final String label;
  final double width;

  const _PeriodHeaderCell({required this.label, required this.width});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
    ),
  );
}

class _PeriodValueCell extends StatelessWidget {
  final int value;
  final Color color;
  final double width;

  const _PeriodValueCell({
    required this.value,
    required this.color,
    required this.width,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Text(
      '$value',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 11,
        color: value > 0 ? color : Colors.grey,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}
