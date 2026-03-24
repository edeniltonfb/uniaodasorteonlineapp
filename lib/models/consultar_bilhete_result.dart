class ConsultarBilheteResult {
  final String nome;
  final String whatsapp;
  final String cidade;
  final List<String> jogos;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ConsultarBilheteResult({
    required this.nome,
    required this.whatsapp,
    required this.cidade,
    required this.jogos,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ConsultarBilheteResult.fromJson(Map<String, dynamic> json) {
    final jogosRaw = json['jogos'];
    return ConsultarBilheteResult(
      nome: (json['nome'] ?? '') as String,
      whatsapp: (json['whatsapp'] ?? '') as String,
      cidade: (json['cidade'] ?? '') as String,
      jogos: jogosRaw is List ? jogosRaw.whereType<String>().toList() : const <String>[],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}
