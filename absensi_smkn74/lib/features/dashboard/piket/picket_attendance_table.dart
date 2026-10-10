import 'package:flutter/material.dart';

class PicketAttendanceTable extends StatelessWidget {
  final String selectedClass;
  final String formattedDate;
  final List<Map<String, dynamic>> listByClass;

  const PicketAttendanceTable({
    super.key,
    required this.selectedClass,
    required this.formattedDate,
    required this.listByClass,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          )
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
                Text(
                  'Kelas: $selectedClass',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
                Text(
                  'Tanggal: $formattedDate',
                  style: const TextStyle(
                      color: Colors.cyanAccent, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            color: Colors.grey.shade100,
            child: Row(
              children: const [
                SizedBox(
                    width: 30,
                    child: Text('No',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold))),
                Expanded(
                    flex: 3,
                    child: Text('Nama Siswa',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold))),
                Expanded(
                    flex: 2,
                    child: Text('NIS',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold))),
                SizedBox(
                    width: 35,
                    child: Text('Hadir',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center)),
                SizedBox(
                    width: 30,
                    child: Text('Izin',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center)),
                SizedBox(
                    width: 30,
                    child: Text('Sakit',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center)),
                SizedBox(
                    width: 32,
                    child: Text('Alfa',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center)),
              ],
            ),
          ),
          const Divider(height: 1),
          listByClass.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'Tidak ada data siswa pada kelas ini.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: listByClass.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = listByClass[index];
                    final status = item['status'].toString().toLowerCase();

                    int h = status == 'hadir' ? 1 : 0;
                    int i = status == 'izin' ? 1 : 0;
                    int s = status == 'sakit' ? 1 : 0;
                    int a = (status == 'alpha' || status == 'alfa') ? 1 : 0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            child: Text('${index + 1}',
                                style: const TextStyle(fontSize: 11)),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                                item['student_name'] ?? 'Siswa',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold)),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                                item['nis_nip'] ?? '-',
                                style: const TextStyle(fontSize: 11)),
                          ),
                          SizedBox(
                            width: 35,
                            child: Text('$h',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: h > 0 ? Colors.green : Colors.grey,
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center),
                          ),
                          SizedBox(
                            width: 30,
                            child: Text('$i',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: i > 0 ? Colors.blue : Colors.grey,
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center),
                          ),
                          SizedBox(
                            width: 30,
                            child: Text('$s',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: s > 0 ? Colors.orange : Colors.grey,
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center),
                          ),
                          SizedBox(
                            width: 32,
                            child: Text('$a',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: a > 0 ? Colors.red : Colors.grey,
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}