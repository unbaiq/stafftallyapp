class TaskModel {

  final int id;
  final String activityName;
  final String? description;
  final String status;
  final String? image;
  final String? voice;
  final String? remark;
  final DateTime startDate;
  final DateTime dueDate;
  final DateTime? completedAt;

  TaskModel({
    required this.id,
    required this.activityName,
    required this.status,
    required this.startDate,
    required this.dueDate,
    this.description,
    this.image,
    this.voice,
    this.remark,
    this.completedAt,
  });

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      id: json["id"],
      activityName: json["activity_name"],
      description: json["description"],
      status: json["status"],
      image: json["image"],
      voice: json["voice"],
      remark: json["remark"],
      startDate: DateTime.parse(json["start_date"]),
      dueDate: DateTime.parse(json["due_date"]),
      completedAt: json["completed_at"] != null
          ? DateTime.parse(json["completed_at"])
          : null,
    );
  }
}