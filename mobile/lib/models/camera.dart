class CameraInfo {
  final int videoid;
  final String tieude;
  final String lienket;
  final int hinhthucid;
  final double kinhdo;
  final double vido;
  final String diachi;
  final String savedAt;

  const CameraInfo({
    required this.videoid,
    required this.tieude,
    required this.lienket,
    required this.hinhthucid,
    required this.kinhdo,
    required this.vido,
    required this.diachi,
    required this.savedAt,
  });

  factory CameraInfo.fromJson(Map<String, dynamic> json) {
    return CameraInfo(
      videoid: (json['videoid'] as num?)?.toInt() ?? 0,
      tieude: json['tieude'] as String? ?? '',
      lienket: json['lienket'] as String? ?? '',
      hinhthucid: (json['hinhthucid'] as num?)?.toInt() ?? 0,
      kinhdo: (json['kinhdo'] as num?)?.toDouble() ?? 0,
      vido: (json['vido'] as num?)?.toDouble() ?? 0,
      diachi: json['diachi'] as String? ?? '',
      savedAt: json['savedAt'] as String? ?? '',
    );
  }
}
