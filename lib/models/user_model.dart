class User {
  final String id;
  final String email;
  final String role; // 'ADMIN', 'TEACHER', 'STUDENT'

  User({required this.id, required this.email, required this.role});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'STUDENT',
    );
  }
}

class Student {
  final String id;
  final String name;
  final String gradeClass;
  final String? parentsEmail;
  final double averageScore;
  final int attendanceRate;

  Student({
    required this.id,
    required this.name,
    required this.gradeClass,
    this.parentsEmail,
    this.averageScore = 0.0,
    this.attendanceRate = 100,
  });

  factory Student.fromJson(Map<String, dynamic> json) {
    return Student(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      gradeClass: json['gradeClass'] ?? '',
      parentsEmail: json['parentsEmail'],
      averageScore: (json['averageScore'] ?? 0).toDouble(),
      attendanceRate: (json['attendanceRate'] ?? 100).toInt(),
    );
  }
}

class Teacher {
  final String id;
  final String name;
  final String subject;

  Teacher({required this.id, required this.name, required this.subject});

  factory Teacher.fromJson(Map<String, dynamic> json) {
    return Teacher(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      subject: json['subject'] ?? '',
    );
  }
}

class Grade {
  final String id;
  final String subject;
  final String examName;
  final double score;
  final double maxScore;
  final String? comments;
  final DateTime date;

  Grade({
    required this.id,
    required this.subject,
    required this.examName,
    required this.score,
    required this.maxScore,
    this.comments,
    required this.date,
  });

  factory Grade.fromJson(Map<String, dynamic> json) {
    return Grade(
      id: json['id'] ?? '',
      subject: json['subject'] ?? '',
      examName: json['examName'] ?? 'Class Assignment',
      score: (json['score'] ?? 0.0).toDouble(),
      maxScore: (json['maxScore'] ?? 100.0).toDouble(),
      comments: json['comments'],
      date: json['date'] != null ? DateTime.parse(json['date']) : DateTime.now(),
    );
  }
}

class ClassSchedule {
  final String id;
  final String subject;
  final String teacherName;
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String roomName;

  ClassSchedule({
    required this.id,
    required this.subject,
    required this.teacherName,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.roomName,
  });

  factory ClassSchedule.fromJson(Map<String, dynamic> json) {
    return ClassSchedule(
      id: json['id'] ?? '',
      subject: json['subject'] ?? '',
      teacherName: json['teacherName'] ?? json['className'] ?? '',
      dayOfWeek: json['dayOfWeek'] ?? '',
      startTime: json['startTime'] ?? '',
      endTime: json['endTime'] ?? '',
      roomName: json['roomName'] ?? 'Room 101',
    );
  }
}

class Announcement {
  final String id;
  final String title;
  final String content;
  final String targetAudience;
  final DateTime createdAt;

  Announcement({
    required this.id,
    required this.title,
    required this.content,
    required this.targetAudience,
    required this.createdAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      targetAudience: json['targetAudience'] ?? 'ALL',
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
    );
  }
}

class Homework {
  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final String subject;

  Homework({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.subject,
  });

  factory Homework.fromJson(Map<String, dynamic> json) {
    return Homework(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : DateTime.now(),
      subject: json['subject'] ?? '',
    );
  }
}

class FeeRecord {
  final String id;
  final String studentName;
  final String title;
  final double amount;
  final String status; // 'PAID', 'PENDING', 'OVERDUE'
  final DateTime dueDate;
  final DateTime? paymentDate;

  FeeRecord({
    required this.id,
    required this.studentName,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.paymentDate,
  });

  factory FeeRecord.fromJson(Map<String, dynamic> json) {
    return FeeRecord(
      id: json['id'] ?? '',
      studentName: json['studentName'] ?? '',
      title: json['title'] ?? '',
      amount: (json['amount'] ?? 0.0).toDouble(),
      status: json['status'] ?? 'PENDING',
      dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : DateTime.now(),
      paymentDate: json['paymentDate'] != null ? DateTime.parse(json['paymentDate']) : null,
    );
  }
}

class LeaveRequest {
  final String id;
  final String name;
  final String role;
  final String reason;
  final DateTime startDate;
  final DateTime endDate;
  final String status; // 'PENDING', 'APPROVED', 'REJECTED'
  final DateTime createdAt;

  LeaveRequest({
    required this.id,
    required this.name,
    required this.role,
    required this.reason,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.createdAt,
  });

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    return LeaveRequest(
      id: json['id'] ?? '',
      name: json['name'] ?? json['userId'] ?? 'User',
      role: json['role'] ?? 'STUDENT',
      reason: json['reason'] ?? '',
      startDate: json['startDate'] != null ? DateTime.parse(json['startDate']) : DateTime.now(),
      endDate: json['endDate'] != null ? DateTime.parse(json['endDate']) : DateTime.now(),
      status: json['status'] ?? 'PENDING',
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
    );
  }
}
