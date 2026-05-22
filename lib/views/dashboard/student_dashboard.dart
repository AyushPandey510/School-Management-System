import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loadingData = true;

  // Student Metrics
  String _studentName = 'Student';
  String _gradeClass = 'Unassigned';
  int _attendanceRate = 100;
  List<dynamic> _grades = [];
  String _aiInsights = '';
  List<dynamic> _homeworks = [];
  List<dynamic> _schedules = [];
  List<dynamic> _fees = [];
  List<dynamic> _leaves = [];
  List<dynamic> _announcements = [];

  // Completed Homework persistence
  List<String> _completedHomeworkIds = [];

  // AI Study Buddy
  final _aiTopicController = TextEditingController();
  String _aiSubject = 'Mathematics';
  bool _generatingQuiz = false;
  List<dynamic>? _quizQuestions;
  Map<int, String> _userAnswers = {};
  bool _quizChecked = false;

  // Leave Form
  final _leaveReasonController = TextEditingController();
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 1));

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _fetchDashboardData();
    _loadCompletedHomeworks();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _aiTopicController.dispose();
    _leaveReasonController.dispose();
    super.dispose();
  }

  Future<void> _loadCompletedHomeworks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _completedHomeworkIds = prefs.getStringList('completed_homeworks') ?? [];
      });
    } catch (e) {
      debugPrint('Error loading completed homeworks checklist: $e');
    }
  }

  Future<void> _toggleHomework(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = List<String>.from(_completedHomeworkIds);
      if (list.contains(id)) {
        list.remove(id);
      } else {
        list.add(id);
      }
      await prefs.setStringList('completed_homeworks', list);
      setState(() {
        _completedHomeworkIds = list;
      });
    } catch (e) {
      debugPrint('Error saving homework status: $e');
    }
  }

  Future<void> _fetchDashboardData() async {
    setState(() {
      _loadingData = true;
    });

    try {
      final response = await ApiService.get('/dashboard');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _attendanceRate = data['attendanceRate'] ?? _attendanceRate;
          _grades = data['grades'] ?? [];
          _aiInsights = data['aiInsights'] ?? '';
          _homeworks = data['homeworks'] ?? [];
          _schedules = data['schedules'] ?? [];
          _fees = data['fees'] ?? [];
          _leaves = data['leaves'] ?? [];
          _announcements = data['announcements'] ?? [];
          if (data['profile'] != null) {
            _studentName = data['profile']['name'] ?? _studentName;
            _gradeClass = data['profile']['gradeClass'] ?? _gradeClass;
          }
        });
      }
    } catch (e) {
      debugPrint('Student Dashboard error: $e');
    } finally {
      setState(() {
        _loadingData = false;
      });
    }
  }

  void _generateAIQuiz() async {
    if (_aiTopicController.text.isEmpty) return;
    setState(() {
      _generatingQuiz = true;
      _quizQuestions = null;
      _userAnswers = {};
      _quizChecked = false;
    });

    try {
      final response = await ApiService.post('/ai/quiz', {
        'subject': _aiSubject,
        'topic': _aiTopicController.text.trim(),
      });

      if (response.statusCode == 201) {
        final quizData = jsonDecode(response.body);
        setState(() {
          _quizQuestions = quizData['questions'];
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate study quiz: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      setState(() {
        _generatingQuiz = false;
      });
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
          const SnackBar(content: Text('Leave request filed successfully!'), backgroundColor: Colors.green),
        );
        _leaveReasonController.clear();
        _fetchDashboardData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error filing leave request: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _simulatePayment(dynamic fee) {
    showDialog(
      context: context,
      builder: (context) {
        bool processing = false;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: const Row(
                children: [
                  Icon(Icons.payment_rounded, color: Colors.indigo),
                  SizedBox(width: 8),
                  Text('Payment Gateway'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Invoice: ${fee['title']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Amount Due: \$${fee['amount']}',
                    style: const TextStyle(fontSize: 18, color: Colors.indigo, fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 24),
                  if (processing) ...[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 16),
                    const Center(
                      child: Text(
                        'Processing secure transaction...',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ),
                  ] else ...[
                    const Text(
                      'Clear this invoice using pre-authorized sample credentials.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: Colors.indigo.withOpacity(0.2)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: const Icon(Icons.credit_card_rounded, color: Colors.indigo),
                      title: const Text('Visa Card ending *4321'),
                      subtitle: const Text('Simulate clearance instantly'),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                      onTap: () async {
                        setModalState(() {
                          processing = true;
                        });
                        await Future.delayed(const Duration(seconds: 2));
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          _markInvoicePaid(fee['id']);
                        }
                      },
                    ),
                  ],
                ],
              ),
              actions: [
                if (!processing)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _markInvoicePaid(String feeId) async {
    try {
      final response = await ApiService.put('/fees/$feeId', {
        'status': 'PAID',
      });

      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment processed! Dues successfully cleared.'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchDashboardData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payment failed: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  double _calculateAverageScore() {
    if (_grades.isEmpty) return 0.0;
    double sum = 0.0;
    for (var grade in _grades) {
      final score = (grade['score'] ?? 0.0).toDouble();
      final maxScore = (grade['maxScore'] ?? 100.0).toDouble();
      sum += (score / maxScore) * 100.0;
    }
    return double.parse((sum / _grades.length).toStringAsFixed(1));
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final double averageScore = _calculateAverageScore();
    final int pendingHomework = _homeworks.length - _completedHomeworkIds.length;
    final int pendingFeesCount = _fees.where((f) => f['status'] == 'PENDING').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EduPulse AI Suite', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Reload Dashboard Data',
            onPressed: _fetchDashboardData,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sign Out',
            onPressed: () => authProvider.logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.analytics_rounded), text: 'Academic Progress'),
            Tab(icon: Icon(Icons.calendar_month_rounded), text: 'My Timetable'),
            Tab(icon: Icon(Icons.assignment_rounded), text: 'Assignments'),
            Tab(icon: Icon(Icons.receipt_long_rounded), text: 'Billing & Invoices'),
            Tab(icon: Icon(Icons.badge_rounded), text: 'Support & Leaves'),
            Tab(icon: Icon(Icons.psychology_rounded), text: 'AI Study Buddy'),
          ],
        ),
      ),
      body: _loadingData
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Analyzing student database metrics...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final double contentPadding = constraints.maxWidth > 800 ? 32.0 : 16.0;

                return SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(contentPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Glassmorphic / Gradient Premium Banner
                        _buildWelcomeBanner(theme, isDark, averageScore, pendingHomework, pendingFeesCount),
                        const SizedBox(height: 24),

                        // Bulletins / Noticeboard section (if announcements present)
                        if (_announcements.isNotEmpty) ...[
                          _buildNoticeBoard(theme),
                          const SizedBox(height: 24),
                        ],

                        // Core Tab Views Renders
                        SizedBox(
                          height: 700,
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildProgressTab(theme),
                              _buildTimetableTab(theme),
                              _buildHomeworkTab(theme),
                              _buildBillingTab(theme),
                              _buildLeavesTab(theme),
                              _buildStudyBuddyTab(theme),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildWelcomeBanner(
    ThemeData theme,
    bool isDark,
    double averageScore,
    int pendingHomework,
    int pendingFees,
  ) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [theme.colorScheme.primary.withOpacity(0.2), theme.colorScheme.secondary.withOpacity(0.25)]
              : [theme.colorScheme.primary.withOpacity(0.08), theme.colorScheme.secondary.withOpacity(0.12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.colorScheme.primary.withOpacity(0.15),
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  _studentName[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 28),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, $_studentName!',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Current Class: $_gradeClass',
                      style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.teal.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.how_to_reg_rounded, color: Colors.teal, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Attendance: $_attendanceRate%',
                      style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 32),
          // Stats Row
          Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.spaceEvenly,
            children: [
              _buildStatsCard(
                theme,
                'Average Score',
                '$averageScore%',
                Icons.emoji_events_rounded,
                Colors.orange,
              ),
              _buildStatsCard(
                theme,
                'Pending Homework',
                '$pendingHomework Tasks',
                Icons.assignment_rounded,
                Colors.blue,
              ),
              _buildStatsCard(
                theme,
                'Dues Alert',
                pendingFees > 0 ? '$pendingFees Invoices' : 'All Clear',
                Icons.payments_rounded,
                pendingFees > 0 ? Colors.redAccent : Colors.green,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(
    ThemeData theme,
    String label,
    String value,
    IconData icon,
    Color accentColor,
  ) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.surface.withOpacity(0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.withOpacity(0.15)),
      ),
      child: Container(
        constraints: const BoxConstraints(minWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: accentColor.withOpacity(0.12),
              child: Icon(icon, color: accentColor, size: 18),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticeBoard(ThemeData theme) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.colorScheme.primary.withOpacity(0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.campaign_rounded, color: Colors.redAccent, size: 24),
                SizedBox(width: 8),
                Text(
                  'School Notice Board',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const Divider(height: 20),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _announcements.length,
              separatorBuilder: (context, index) => const Divider(height: 16),
              itemBuilder: (context, index) {
                final notice = _announcements[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    notice['title'] ?? 'Announcement',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(notice['content'] ?? ''),
                  ),
                  trailing: Text(
                    notice['createdAt'] != null
                        ? notice['createdAt'].toString().split('T')[0]
                        : '',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // TAB 1: ACADEMIC PROGRESS
  Widget _buildProgressTab(ThemeData theme) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // AI Reports Section
          if (_aiInsights.isNotEmpty) ...[
            const Text(
              'AI Study Advisor insights',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: theme.colorScheme.secondary.withOpacity(0.04),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: theme.colorScheme.secondary.withOpacity(0.12)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.insights_rounded, color: theme.colorScheme.secondary),
                        const SizedBox(width: 8),
                        const Text(
                          'EduPulse Performance Review',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text(
                      _aiInsights,
                      style: const TextStyle(height: 1.5, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],

          const Text(
            'Grades & Scores Circular Roster',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),

          _grades.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(48),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: const Center(
                    child: Text('No graded scores posted by teachers yet.', style: TextStyle(color: Colors.grey)),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _grades.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final grade = _grades[index];
                    final double score = (grade['score'] ?? 0.0).toDouble();
                    final double maxScore = (grade['maxScore'] ?? 100.0).toDouble();
                    final double pct = (score / maxScore) * 100;

                    Color scoreColor = Colors.green;
                    if (pct < 60) {
                      scoreColor = Colors.redAccent;
                    } else if (pct < 80) {
                      scoreColor = Colors.orangeAccent;
                    }

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.withOpacity(0.15)),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        leading: CircleAvatar(
                          backgroundColor: scoreColor.withOpacity(0.12),
                          radius: 26,
                          child: Text(
                            '${pct.toInt()}%',
                            style: TextStyle(color: scoreColor, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        title: Text(grade['subject'] ?? 'Subject', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(grade['examName'] ?? 'Assignment', style: const TextStyle(fontSize: 12)),
                            if (grade['comments'] != null && grade['comments'].toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '"${grade['comments']}"',
                                style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[600], fontSize: 11),
                              ),
                            ]
                          ],
                        ),
                        trailing: Text(
                          '${pct.toInt()} / 100',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700]),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  // TAB 2: MY TIMETABLE
  Widget _buildTimetableTab(ThemeData theme) {
    if (_schedules.isEmpty) {
      return const Center(
        child: Text('No class schedules loaded for this roster.', style: TextStyle(color: Colors.grey)),
      );
    }

    // Group schedules by day of the week
    final Map<String, List<dynamic>> groupedSchedules = {};
    for (var slot in _schedules) {
      final day = (slot['dayOfWeek'] ?? 'MONDAY').toString().toUpperCase();
      groupedSchedules.putIfAbsent(day, () => []).add(slot);
    }

    final daysOrdered = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Weekly Schedule Tracker',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          ...daysOrdered.map((day) {
            final slots = groupedSchedules[day];
            if (slots == null || slots.isEmpty) return const SizedBox.shrink();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                  child: Text(
                    day,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                      letterSpacing: 1.2,
                      fontSize: 12,
                    ),
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: slots.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final s = slots[index];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.withOpacity(0.12)),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.secondary.withOpacity(0.1),
                          child: Icon(Icons.menu_book_rounded, color: theme.colorScheme.secondary, size: 18),
                        ),
                        title: Text(s['subject'] ?? 'Subject', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text(
                          'Instructor: ${s['teacherName']} • ${s['startTime']} - ${s['endTime']}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s['roomName'] ?? 'Room 101',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.indigo),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
            );
          }),
        ],
      ),
    );
  }

  // TAB 3: ASSIGNMENTS / HOMEWORK
  Widget _buildHomeworkTab(ThemeData theme) {
    if (_homeworks.isEmpty) {
      return const Center(
        child: Text('No assigned homework found!', style: TextStyle(color: Colors.grey)),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Assigned Homework Checklists',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _homeworks.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final h = _homeworks[index];
              final id = h['id'].toString();
              final isCompleted = _completedHomeworkIds.contains(id);
              final dueDateStr = h['dueDate'].toString().split('T')[0];

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isCompleted ? Colors.green.withOpacity(0.3) : Colors.grey.withOpacity(0.15),
                  ),
                ),
                color: isCompleted ? Colors.green.withOpacity(0.01) : null,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Checkbox(
                        value: isCompleted,
                        activeColor: Colors.green,
                        onChanged: (_) => _toggleHomework(id),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  h['subject'] ?? 'Subject',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'Due: $dueDateStr',
                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              h['title'] ?? 'Homework Title',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                decoration: isCompleted ? TextDecoration.lineThrough : null,
                                color: isCompleted ? Colors.grey : null,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              h['description'] ?? '',
                              style: TextStyle(
                                fontSize: 13,
                                color: isCompleted ? Colors.grey : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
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

  // TAB 4: BILLING & INVOICES
  Widget _buildBillingTab(ThemeData theme) {
    if (_fees.isEmpty) {
      return const Center(
        child: Text('No fee invoices generated.', style: TextStyle(color: Colors.grey)),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tuition Fees & Payments Ledger',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _fees.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final fee = _fees[index];
              final String status = fee['status'] ?? 'PENDING';
              final isPaid = status == 'PAID';

              Color pillColor = Colors.orangeAccent;
              if (isPaid) pillColor = Colors.green;

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.withOpacity(0.15)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: pillColor.withOpacity(0.12),
                        child: Icon(
                          isPaid ? Icons.check_circle_outline_rounded : Icons.pending_actions_rounded,
                          color: pillColor,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fee['title'] ?? 'Tuition Invoice',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Due: ${fee['dueDate'] != null ? fee['dueDate'].toString().split('T')[0] : ''}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            if (isPaid && fee['paymentDate'] != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Paid on: ${fee['paymentDate'].toString().split('T')[0]}',
                                style: const TextStyle(fontSize: 11, color: Colors.teal),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '\$${fee['amount']}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (!isPaid)
                            ElevatedButton(
                              onPressed: () => _simulatePayment(fee),
                              style: ElevatedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              child: const Text('Pay Dues', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'PAID',
                                style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10),
                              ),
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

  // TAB 5: SUPPORT & LEAVES
  Widget _buildLeavesTab(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Apply Form
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: theme.colorScheme.primary.withOpacity(0.15)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.event_busy_rounded, color: Colors.indigo),
                      SizedBox(width: 8),
                      Text('File Student Leaves Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _leaveReasonController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Leave Reason / Exigency explanation',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    title: const Text('Start Date'),
                    subtitle: Text('${_startDate.toLocal()}'.split(' ')[0]),
                    trailing: const Icon(Icons.calendar_today_rounded),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _startDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 7)),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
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
                    trailing: const Icon(Icons.calendar_today_rounded),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _endDate,
                        firstDate: _startDate,
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) {
                        setState(() {
                          _endDate = picked;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _submitLeaveRequest,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('File Application', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          const Text(
            'Leave History Statuses',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),

          _leaves.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: const Center(
                    child: Text('No leave logs registered yet.', style: TextStyle(color: Colors.grey)),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _leaves.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final req = _leaves[index];
                    final start = req['startDate'].toString().split('T')[0];
                    final end = req['endDate'].toString().split('T')[0];
                    final String status = req['status'] ?? 'PENDING';

                    Color badgeColor = Colors.orangeAccent;
                    if (status == 'APPROVED') badgeColor = Colors.green;
                    if (status == 'REJECTED') badgeColor = Colors.redAccent;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.withOpacity(0.12)),
                      ),
                      child: ListTile(
                        title: Text('Reason: "${req['reason']}"', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text('Duration: $start to $end', style: const TextStyle(fontSize: 12)),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(color: badgeColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  // TAB 6: AI STUDY BUDDY
  Widget _buildStudyBuddyTab(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prompt builder Panel
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.star_rounded, color: theme.colorScheme.primary, size: 28),
                      const SizedBox(width: 12),
                      const Text(
                        'AI Study Buddy Assistant',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Formulate deep study guides or generate live evaluation quizzes using the Google Gemini model.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const Divider(height: 24),
                  TextFormField(
                    controller: _aiTopicController,
                    decoration: InputDecoration(
                      labelText: 'Input Topic study guide',
                      hintText: 'e.g. Quadratic Equations, Solar System...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.psychology_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _aiSubject,
                    decoration: InputDecoration(
                      labelText: 'Select Target Subject Category',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Mathematics', child: Text('Mathematics')),
                      DropdownMenuItem(value: 'Science', child: Text('Science')),
                      DropdownMenuItem(value: 'History', child: Text('History')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _aiSubject = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _generatingQuiz ? null : _generateAIQuiz,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _generatingQuiz
                        ? const CircularProgressIndicator(color: Colors.indigo)
                        : const Text('Generate Custom Quiz', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Render Quiz questions
          if (_quizQuestions != null) ...[
            const Text(
              'Evaluation Practice Quiz',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _quizQuestions!.length,
              itemBuilder: (context, index) {
                final q = _quizQuestions![index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.grey.withOpacity(0.12)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Question ${index + 1}: ${q['question']}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        const SizedBox(height: 12),
                        ...(q['options'] as List).map((opt) {
                          final selected = _userAnswers[index] == opt;
                          final isCorrectAnswer = opt == q['correctAnswer'];

                          Color cardBg = Colors.grey.withOpacity(0.03);
                          Color borderColor = Colors.transparent;

                          if (selected) {
                            cardBg = theme.colorScheme.primary.withOpacity(0.08);
                            borderColor = theme.colorScheme.primary;
                          }

                          if (_quizChecked) {
                            if (isCorrectAnswer) {
                              cardBg = Colors.green.withOpacity(0.12);
                              borderColor = Colors.green;
                            } else if (selected && !isCorrectAnswer) {
                              cardBg = Colors.red.withOpacity(0.12);
                              borderColor = Colors.red;
                            }
                          }

                          return InkWell(
                            onTap: _quizChecked
                                ? null
                                : () {
                                    setState(() {
                                      _userAnswers[index] = opt;
                                    });
                                  },
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    color: selected ? theme.colorScheme.primary : Colors.grey,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(opt)),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (_quizChecked && q['explanation'] != null) ...[
                          const Divider(height: 20),
                          Text(
                            'Explanation: ${q['explanation']}',
                            style: const TextStyle(fontSize: 12, color: Colors.teal, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            if (!_quizChecked)
              ElevatedButton(
                onPressed: _userAnswers.length < _quizQuestions!.length
                    ? null
                    : () {
                        setState(() {
                          _quizChecked = true;
                        });
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Verify My Answers', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ],
      ),
    );
  }
}
