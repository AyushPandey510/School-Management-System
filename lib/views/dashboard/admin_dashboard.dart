import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loadingData = true;

  // Stats & Lists
  Map<String, dynamic> _stats = {
    'totalStudents': 0,
    'totalTeachers': 0,
    'totalClasses': 0,
    'pendingLeaves': 0,
    'attendanceRate': 100,
    'feesCollectionRate': 100,
  };
  List<dynamic> _students = [];
  List<dynamic> _leaves = [];
  List<dynamic> _fees = [];

  // Announcement Form Controllers
  final _noticeTitleController = TextEditingController();
  final _noticeContentController = TextEditingController();
  String _noticeTarget = 'ALL';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchAdminData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _noticeTitleController.dispose();
    _noticeContentController.dispose();
    super.dispose();
  }

  Future<void> _fetchAdminData() async {
    setState(() {
      _loadingData = true;
    });

    try {
      final statsResponse = await ApiService.get('/dashboard');
      if (statsResponse.statusCode == 200) {
        final data = jsonDecode(statsResponse.body);
        _stats = data['stats'] ?? _stats;
      }

      final studentResponse = await ApiService.get('/students');
      if (studentResponse.statusCode == 200) {
        _students = jsonDecode(studentResponse.body);
      }

      final leavesResponse = await ApiService.get('/leaves');
      if (leavesResponse.statusCode == 200) {
        _leaves = jsonDecode(leavesResponse.body);
      }

      final feesResponse = await ApiService.get('/fees');
      if (feesResponse.statusCode == 200) {
        _fees = jsonDecode(feesResponse.body);
      }
    } catch (e) {
      debugPrint('Admin Dashboard error: $e');
    } finally {
      setState(() {
        _loadingData = false;
      });
    }
  }

  void _postNotice() async {
    if (_noticeTitleController.text.isEmpty || _noticeContentController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill out notice title and content')),
      );
      return;
    }

    try {
      final response = await ApiService.post('/announcements', {
        'title': _noticeTitleController.text.trim(),
        'content': _noticeContentController.text.trim(),
        'targetAudience': _noticeTarget,
      });

      if (response.statusCode == 201 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notice posted successfully!'), backgroundColor: Colors.green),
        );
        _noticeTitleController.clear();
        _noticeContentController.clear();
        _noticeTarget = 'ALL';
        _fetchAdminData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error posting notice: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _reviewLeave(String id, String status) async {
    try {
      final response = await ApiService.put('/leaves/$id', {'status': status});
      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Leave request successfully $status!'),
            backgroundColor: status == 'APPROVED' ? Colors.green : Colors.redAccent,
          ),
        );
        _fetchAdminData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating leave: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _collectFee(String id) async {
    try {
      final response = await ApiService.put('/fees/$id', {'status': 'PAID'});
      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment recorded! Invoice marked as PAID.'), backgroundColor: Colors.green),
        );
        _fetchAdminData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating payment: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('EduPulse Admin Console', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchAdminData),
          IconButton(icon: const Icon(Icons.logout_rounded), onPressed: () => authProvider.logout()),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.analytics_outlined), text: 'Stats & Roster'),
            Tab(icon: Icon(Icons.event_busy_outlined), text: 'Leave Approvals'),
            Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Billing & Fees'),
            Tab(icon: Icon(Icons.campaign_outlined), text: 'Notices'),
          ],
        ),
      ),
      body: _loadingData
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildStatsTab(theme),
                _buildLeavesTab(theme),
                _buildFeesTab(theme),
                _buildNoticesTab(theme),
              ],
            ),
    );
  }

  Widget _buildStatsTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Operational Banner
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [theme.colorScheme.primary, theme.colorScheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Operations Console',
                  style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Roster logs, leave pipelines, and collections indicators.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Metrics Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 600 ? 3 : 2;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: cols,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: constraints.maxWidth > 600 ? 1.4 : 1.2,
                children: [
                  _buildMetricCard('Total Students', _stats['totalStudents'].toString(), Icons.people, Colors.blue),
                  _buildMetricCard('Total Teachers', _stats['totalTeachers'].toString(), Icons.assignment_ind, Colors.green),
                  _buildMetricCard('Active Classes', _stats['totalClasses'].toString(), Icons.school, Colors.orange),
                  _buildMetricCard('Leaves Pipeline', _stats['pendingLeaves'].toString(), Icons.event_busy, Colors.redAccent),
                  _buildMetricCard('Attendance Rate', '${_stats['attendanceRate']}%', Icons.check_circle_outline, Colors.teal),
                  _buildMetricCard('Collections Rate', '${_stats['feesCollectionRate']}%', Icons.payments, Colors.purple),
                ],
              );
            },
          ),
          const SizedBox(height: 32),

          // Student Roster
          Text('Registered Roster', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _students.isEmpty
              ? const Card(child: Padding(padding: EdgeInsets.all(24.0), child: Center(child: Text('No students found.'))))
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
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
                          child: Text(student['name']?[0] ?? 'S', style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                        ),
                        title: Text(student['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${student['gradeClass']} • ${student['email']}'),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildLeavesTab(ThemeData theme) {
    final pending = _leaves.where((l) => l['status'] == 'PENDING').toList();
    final history = _leaves.where((l) => l['status'] != 'PENDING').toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Pending Leaves Approvals', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          pending.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade200), borderRadius: BorderRadius.circular(16)),
                  child: const Center(child: Text('No pending leave requests.', style: TextStyle(color: Colors.grey))),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: pending.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final leave = pending[index];
                    final start = DateTime.parse(leave['startDate']);
                    final end = DateTime.parse(leave['endDate']);
                    final days = end.difference(start).inDays + 1;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: theme.colorScheme.error.withOpacity(0.1),
                                  child: Icon(Icons.person, color: theme.colorScheme.error),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(leave['name'] ?? 'User', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                      Text('${leave['role']} • $days Day(s) Leave', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text('Reason: "${leave['reason']}"', style: const TextStyle(height: 1.4)),
                            const Divider(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  icon: const Icon(Icons.cancel_outlined, color: Colors.red),
                                  label: const Text('Reject', style: TextStyle(color: Colors.red)),
                                  onPressed: () => _reviewLeave(leave['id'], 'REJECTED'),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.check_circle_outline, color: Colors.white),
                                  label: const Text('Approve'),
                                  onPressed: () => _reviewLeave(leave['id'], 'APPROVED'),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          const SizedBox(height: 32),

          // Leave History
          Text('Leave History', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          history.isEmpty
              ? const Center(child: Text('No historical leave records.'))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: history.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final leave = history[index];
                    final isApproved = leave['status'] == 'APPROVED';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(leave['name'] ?? 'User', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('Status: ${leave['status']} • Reason: ${leave['reason']}'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isApproved ? Colors.green.withOpacity(0.12) : Colors.red.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          leave['status'],
                          style: TextStyle(color: isApproved ? Colors.green : Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildFeesTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Financial Outstanding Billings', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _fees.isEmpty
              ? const Card(child: Padding(padding: EdgeInsets.all(24.0), child: Center(child: Text('No billing records found.'))))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _fees.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final fee = _fees[index];
                    final isPaid = fee['status'] == 'PAID';
                    
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        title: Text(fee['title'] ?? 'School Fee', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Student: ${fee['studentName']} • Due Date: ${fee['dueDate'].toString().split("T")[0]}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('\$${fee['amount']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(width: 12),
                            isPaid
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                                    child: const Text('PAID', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
                                  )
                                : ElevatedButton(
                                    onPressed: () => _collectFee(fee['id']),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: theme.colorScheme.primary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    child: const Text('Collect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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

  Widget _buildNoticesTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.campaign, color: theme.colorScheme.primary, size: 28),
                      const SizedBox(width: 12),
                      const Text('Post School Announcement', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _noticeTitleController,
                    decoration: InputDecoration(
                      labelText: 'Announcement Title',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _noticeContentController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Content Details',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _noticeTarget,
                    decoration: InputDecoration(
                      labelText: 'Target Audience Group',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All (Students & Teachers)')),
                      DropdownMenuItem(value: 'TEACHERS', child: Text('Teachers Only')),
                      DropdownMenuItem(value: 'STUDENTS', child: Text('Students Only')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _noticeTarget = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _postNotice,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Post Announcement', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String val, IconData icon, Color color) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey[600], fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: color, size: 18),
                ),
              ],
            ),
            Text(val, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
