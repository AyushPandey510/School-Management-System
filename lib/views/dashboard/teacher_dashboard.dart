import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loadingData = true;

  // Teacher Profile & Data
  String _teacherSubject = 'Mathematics';
  List<dynamic> _students = [];
  List<dynamic> _schedules = [];
  List<dynamic> _leaves = [];

  // Grade Book Input
  String? _selectedStudentId;
  String _selectedExamName = 'Class Assignment';
  final _scoreController = TextEditingController();
  final _commentController = TextEditingController();

  // AI Planner
  final _aiTopicController = TextEditingController();
  String _aiGradeLevel = 'Grade 10';
  bool _generatingQuiz = false;
  bool _generatingLesson = false;
  dynamic _aiQuizResult;
  dynamic _aiLessonResult;

  // Leave Form
  final _leaveReasonController = TextEditingController();
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 1));

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchTeacherData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scoreController.dispose();
    _commentController.dispose();
    _aiTopicController.dispose();
    _leaveReasonController.dispose();
    super.dispose();
  }

  Future<void> _fetchTeacherData() async {
    setState(() {
      _loadingData = true;
    });

    try {
      final response = await ApiService.get('/dashboard');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _students = data['students'] ?? [];
        _schedules = data['schedules'] ?? [];
        _leaves = data['leaves'] ?? [];
        if (data['profile'] != null) {
          _teacherSubject = data['profile']['subject'] ?? _teacherSubject;
        }
      }
    } catch (e) {
      debugPrint('Teacher Dashboard error: $e');
    } finally {
      setState(() {
        _loadingData = false;
      });
    }
  }

  void _submitGrade() async {
    if (_selectedStudentId == null || _scoreController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a student and enter a score')),
      );
      return;
    }

    try {
      final response = await ApiService.post('/grades', {
        'studentId': _selectedStudentId,
        'subject': _teacherSubject,
        'examName': _selectedExamName,
        'score': double.parse(_scoreController.text),
        'maxScore': 100.0,
        'comments': _commentController.text,
      });

      if (response.statusCode == 201 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Grade logged successfully!'), backgroundColor: Colors.green),
        );
        _scoreController.clear();
        _commentController.clear();
        _selectedStudentId = null;
        Navigator.of(context).pop(); // close modal
        _fetchTeacherData(); // reload
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving grade: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _submitAttendance(String studentId, String status) async {
    try {
      final response = await ApiService.post('/attendance', {
        'studentId': studentId,
        'status': status,
      });

      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Attendance marked as $status!'),
            backgroundColor: status == 'PRESENT' ? Colors.green : Colors.orangeAccent,
            duration: const Duration(milliseconds: 800),
          ),
        );
        _fetchTeacherData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error marking attendance: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _submitLeaveRequest() async {
    if (_leaveReasonController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please specify leave reason.')),
      );
      return;
    }

    try {
      final response = await ApiService.post('/leaves', {
        'startDate': _startDate.toIso8601String(),
        'endDate': _endDate.toIso8601String(),
        'reason': _leaveReasonController.text.trim(),
      });

      if (response.statusCode == 201 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Leave request filed!'), backgroundColor: Colors.green),
        );
        _leaveReasonController.clear();
        _fetchTeacherData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error filing leave: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _generateAIQuiz() async {
    if (_aiTopicController.text.isEmpty) return;
    setState(() {
      _generatingQuiz = true;
      _aiQuizResult = null;
    });

    try {
      final response = await ApiService.post('/ai/quiz', {
        'subject': _teacherSubject,
        'topic': _aiTopicController.text.trim(),
      });

      if (response.statusCode == 201) {
        setState(() {
          _aiQuizResult = jsonDecode(response.body);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate quiz: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      setState(() {
        _generatingQuiz = false;
      });
    }
  }

  void _generateAILessonPlan() async {
    if (_aiTopicController.text.isEmpty) return;
    setState(() {
      _generatingLesson = true;
      _aiLessonResult = null;
    });

    try {
      final response = await ApiService.post('/ai/lesson', {
        'subject': _teacherSubject,
        'topic': _aiTopicController.text.trim(),
        'grade': _aiGradeLevel,
      });

      if (response.statusCode == 200) {
        setState(() {
          _aiLessonResult = jsonDecode(response.body);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate lesson: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      setState(() {
        _generatingLesson = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Teacher Console ($_teacherSubject)', style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchTeacherData),
          IconButton(icon: const Icon(Icons.logout_rounded), onPressed: () => authProvider.logout()),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.assignment_ind), text: 'Student Roster'),
            Tab(icon: Icon(Icons.calendar_today), text: 'My Schedule'),
            Tab(icon: Icon(Icons.psychology), text: 'AI Copilot'),
            Tab(icon: Icon(Icons.badge), text: 'Leave filings'),
          ],
        ),
      ),
      body: _loadingData
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildStudentsTab(),
                _buildScheduleTab(),
                _buildAiCopilotTab(),
                _buildLeavesTab(),
              ],
            ),
    );
  }

  Widget _buildStudentsTab() {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Subject Enrollment Class', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                icon: const Icon(Icons.add_chart),
                label: const Text('Log Results'),
                onPressed: () => _showAddGradeModal(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _students.isEmpty
              ? const Card(child: Padding(padding: EdgeInsets.all(24.0), child: Center(child: Text('No students registered.'))))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _students.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final student = _students[index];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                                  child: Text(student['name']?[0] ?? 'S', style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(student['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                      Text('${student['gradeClass']} • Avg Score: ${student['averageScore']}%', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                                  child: Text('Attendance: ${student['attendanceRate']}%', style: const TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                const Text('Log Attendance: ', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                const Spacer(),
                                TextButton.icon(
                                  icon: const Icon(Icons.check_circle, color: Colors.green, size: 16),
                                  label: const Text('Present', style: TextStyle(color: Colors.green, fontSize: 13)),
                                  onPressed: () => _submitAttendance(student['id'], 'PRESENT'),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  icon: const Icon(Icons.access_time_filled, color: Colors.amber, size: 16),
                                  label: const Text('Late', style: TextStyle(color: Colors.amber, fontSize: 13)),
                                  onPressed: () => _submitAttendance(student['id'], 'LATE'),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  icon: const Icon(Icons.cancel, color: Colors.red, size: 16),
                                  label: const Text('Absent', style: TextStyle(color: Colors.red, fontSize: 13)),
                                  onPressed: () => _submitAttendance(student['id'], 'ABSENT'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildScheduleTab() {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Weekly Teaching Timetable', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _schedules.isEmpty
              ? const Card(child: Padding(padding: EdgeInsets.all(24.0), child: Center(child: Text('No teaching slots assigned.'))))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _schedules.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final slot = _schedules[index];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.secondary.withOpacity(0.1),
                          child: Icon(Icons.class_outlined, color: theme.colorScheme.secondary),
                        ),
                        title: Text('${slot['subject']} (${slot['className']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${slot['dayOfWeek']} • ${slot['startTime']} - ${slot['endTime']}'),
                        trailing: Text(slot['roomName'] ?? 'Room 101', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildAiCopilotTab() {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.psychology, color: theme.colorScheme.primary, size: 28),
                      const SizedBox(width: 12),
                      Text('Gemini Classroom Blueprint Builder', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _aiTopicController,
                    decoration: InputDecoration(
                      labelText: 'Design topic subject blueprint',
                      hintText: 'e.g. Fraction equations, respiration cycle, etc.',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _aiGradeLevel,
                    decoration: InputDecoration(
                      labelText: 'Target Grade Level',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Grade 8', child: Text('Middle School (Grade 8)')),
                      DropdownMenuItem(value: 'Grade 10', child: Text('High School (Grade 10)')),
                      DropdownMenuItem(value: 'Grade 12', child: Text('Advanced (Grade 12)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _aiGradeLevel = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.quiz_outlined),
                          label: const Text('AI Quiz'),
                          onPressed: (_generatingQuiz || _generatingLesson) ? null : _generateAIQuiz,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.article_outlined),
                          label: const Text('AI Lesson'),
                          onPressed: (_generatingQuiz || _generatingLesson) ? null : _generateAILessonPlan,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          if (_generatingQuiz || _generatingLesson)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('AI is outlining instructional designs...', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            ),

          if (_aiQuizResult != null) ...[
            Text('Generated AI Study Quiz', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...(_aiQuizResult['questions'] as List).map((q) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(q['question'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      ...(q['options'] as List).map((opt) {
                        final correct = opt == q['correctAnswer'];
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: correct ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(correct ? Icons.check_circle : Icons.circle_outlined, color: correct ? Colors.green : Colors.grey, size: 16),
                              const SizedBox(width: 8),
                              Text(opt),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            }),
          ],

          if (_aiLessonResult != null) ...[
            Text('Generated AI Lesson Plan', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_aiLessonResult['title'] ?? 'Lesson Plan', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    Text('Target: ${_aiLessonResult['gradeLevel']} • Duration: ${_aiLessonResult['duration']}', style: const TextStyle(color: Colors.grey)),
                    const Divider(height: 24),
                    const Text('Objectives:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ...(_aiLessonResult['objectives'] as List).map((o) => Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $o'))),
                    const SizedBox(height: 12),
                    const Text('Introduction:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(_aiLessonResult['introduction'] ?? '', style: const TextStyle(height: 1.4)),
                    const SizedBox(height: 12),
                    const Text('Main Activity:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(_aiLessonResult['mainActivity'] ?? '', style: const TextStyle(height: 1.4)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLeavesTab() {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Apply Leave
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.event_busy, color: theme.colorScheme.primary, size: 28),
                      const SizedBox(width: 12),
                      const Text('File Leave Application', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _leaveReasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Detailed Leave Reason',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    title: const Text('Start Date'),
                    subtitle: Text('${_startDate.toLocal()}'.split(' ')[0]),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _startDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() {
                          _startDate = picked;
                        });
                      }
                    },
                  ),
                  ListTile(
                    title: const Text('End Date'),
                    subtitle: Text('${_endDate.toLocal()}'.split(' ')[0]),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _endDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 30)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() {
                          _endDate = picked;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _submitLeaveRequest,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Submit Application', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          Text('Your Filed Absences History', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _leaves.isEmpty
              ? const Center(child: Text('No leave applications filed yet.'))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _leaves.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final request = _leaves[index];
                    final start = DateTime.parse(request['startDate']).toString().split(' ')[0];
                    final end = DateTime.parse(request['endDate']).toString().split(' ')[0];
                    final status = request['status'] ?? 'PENDING';

                    Color statusColor = Colors.orange;
                    if (status == 'APPROVED') statusColor = Colors.green;
                    if (status == 'REJECTED') statusColor = Colors.red;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        title: Text('Reason: "${request['reason']}"', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Dates: $start to $end'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                          child: Text(status, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  void _showAddGradeModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Record Exam Marks / Results', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    value: _selectedStudentId,
                    hint: const Text('Select Enrolled Student'),
                    items: _students.map((s) {
                      return DropdownMenuItem<String>(value: s['id'] as String, child: Text(s['name'] as String));
                    }).toList(),
                    onChanged: (val) {
                      setModalState(() {
                        _selectedStudentId = val;
                      });
                    },
                    decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedExamName,
                    decoration: InputDecoration(
                      labelText: 'Exam Title / Assignment Name',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Class Assignment', child: Text('Class Assignment')),
                      DropdownMenuItem(value: 'Midterm Examination', child: Text('Midterm Examination')),
                      DropdownMenuItem(value: 'Final Semester Exam', child: Text('Final Semester Exam')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() {
                          _selectedExamName = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _scoreController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Exam Score Percentage (%)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      prefixIcon: const Icon(Icons.percent),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _commentController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Grade Book Remarks (Optional)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      prefixIcon: const Icon(Icons.comment),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _submitGrade,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Post Exam Results', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
