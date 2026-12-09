class Machine {
  final int id;
  final String name;
  final String location;
  final String status; // works | service | off

  Machine({
    required this.id,
    required this.name,
    required this.location,
    this.status = 'works',
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'location': location,
        'status': status,
      };

  factory Machine.fromMap(Map<String, Object?> map) => Machine(
        id: map['id'] as int,
        name: map['name'] as String,
        location: map['location'] as String? ?? '',
        status: map['status'] as String? ?? 'works',
      );
}
