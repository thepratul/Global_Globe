import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'account_screen.dart';
import 'add_globe_screen.dart';
import 'add_group_screen.dart';
import 'manage_group_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _authService = AuthService();

  List<Map<String, dynamic>> _globes = [];
  List<Map<String, dynamic>> _groups = [];

  bool _isLoadingGlobes = true;
  bool _isLoadingGroups = true;

  @override
  void initState() {
    super.initState();
    _loadGlobes();
    _loadGroups();
  }

  Future<void> _loadGlobes() async {
    setState(() => _isLoadingGlobes = true);
    try {
      final persisted = await _authService.loadPersistedGlobes();
      if (mounted) {
        setState(() {
          _globes = persisted;
          _isLoadingGlobes = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingGlobes = false);
        _showError('Error loading globes: $e');
      }
    }
  }

  Future<void> _navigateToAddGlobe() async {
    final existingIds = _globes
        .map((g) => g['globeId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AddGlobeScreen(alreadyAddedIds: existingIds),
      ),
    );

    if (result != null && mounted) {
      final alreadyExists = _globes.any(
        (g) => g['globeId'] == result['globeId'],
      );
      if (!alreadyExists) {
        await _authService.addPersistedGlobe(result);
        if (mounted) {
          setState(() {
            _globes = List.from(_globes)..add(result);
          });
        }
      }
    }
  }

  Future<void> _loadGroups() async {
    setState(() => _isLoadingGroups = true);
    try {
      final result = await _authService.listGroups();
      if (mounted) {
        setState(() {
          if (result['success'] == true) {
            _groups = List<Map<String, dynamic>>.from(result['data'] ?? []);
          } else {
            _groups = [];
            if (result['error'] != null) _showError(result['error']);
          }
          _isLoadingGroups = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingGroups = false);
        _showError('Error loading groups: $e');
      }
    }
  }

  Future<void> _navigateToAddGroup() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddGroupScreen()),
    );
    if (result != null && mounted) {
      setState(() {
        final alreadyExists =
            _groups.any((g) => g['groupId'] == result['groupId']);
        if (!alreadyExists) {
          _groups = List.from(_groups)..add(result);
        }
      });
    }
  }

  Future<void> _handleLogout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadGlobes(), _loadGroups()]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: _buildAppBar(),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        color: const Color(0xFF2563EB),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWelcomeBanner(),
              const SizedBox(height: 24),
              _buildGlobesSection(),
              const SizedBox(height: 24),
              _buildGroupsSection(),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text(
        'Twoglobes',
        style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.4),
      ),
      backgroundColor: const Color(0xFF1D4ED8),
      foregroundColor: Colors.white,
      elevation: 0,
      actions: [
        IconButton(
          icon: const Icon(Icons.account_circle_outlined),
          tooltip: 'Account',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AccountScreen()),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Refresh',
          onPressed: _refreshAll,
        ),
        IconButton(
          icon: const Icon(Icons.logout_rounded),
          tooltip: 'Logout',
          onPressed: _handleLogout,
        ),
      ],
    );
  }

  Widget _buildWelcomeBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4ED8), Color(0xFF2563EB), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4D2563EB),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back!',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage your IoT globes and groups',
                  style: TextStyle(fontSize: 13, color: Color(0xFFBFDBFE)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.public, color: Colors.white, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildGlobesSection() {
    return _SectionCard(
      title: 'Globes',
      icon: Icons.public_rounded,
      accentColor: const Color(0xFF2563EB),
      onAdd: _navigateToAddGlobe,
      addLabel: 'Add Globe',
      isLoading: _isLoadingGlobes,
      isEmpty: _globes.isEmpty,
      emptyIcon: Icons.public_off_outlined,
      emptyTitle: 'No globe configured',
      emptySubtitle: 'Tap "Add Globe" to connect your first IoT globe',
      listHeight: 220,
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: _globes.length,
        itemBuilder: (context, index) => _GlobeTile(globe: _globes[index]),
      ),
    );
  }

  Widget _buildGroupsSection() {
    final bool hasGlobes = _globes.isNotEmpty;
    return _SectionCard(
      title: 'Groups',
      icon: Icons.workspaces_rounded,
      accentColor: const Color(0xFF7C3AED),
      onAdd: hasGlobes ? _navigateToAddGroup : null,
      addLabel: 'Add Group',
      isLoading: _isLoadingGroups,
      isEmpty: _groups.isEmpty,
      emptyIcon:
          hasGlobes ? Icons.group_add_outlined : Icons.lock_outline_rounded,
      emptyTitle: hasGlobes ? 'No groups yet' : 'No globe configured',
      emptySubtitle: hasGlobes
          ? 'Tap "Add Group" to create your first group'
          : 'Add a globe first before creating groups',
      listHeight: 260,
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: _groups.length,
        itemBuilder: (context, index) =>
            _GroupTile(group: _groups[index], myGlobes: _globes),
      ),
    );
  }
}

class _SectionCard extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onAdd;
  final String addLabel;
  final bool isLoading;
  final bool isEmpty;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final double listHeight;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.onAdd,
    required this.addLabel,
    required this.isLoading,
    required this.isEmpty,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.listHeight,
    required this.child,
  });

  @override
  State<_SectionCard> createState() => _SectionCardState();
}

class _SectionCardState extends State<_SectionCard> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.accentColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(widget.icon, color: widget.accentColor, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const Spacer(),
                _AddButton(
                  label: widget.addLabel,
                  color: widget.onAdd != null
                      ? widget.accentColor
                      : Colors.grey.shade300,
                  onPressed: widget.onAdd ?? () {},
                  disabled: widget.onAdd == null,
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          if (widget.isLoading)
            SizedBox(
              height: 100,
              child: Center(
                child: CircularProgressIndicator(
                    color: widget.accentColor, strokeWidth: 2.5),
              ),
            )
          else if (widget.isEmpty)
            _EmptyState(
              icon: widget.emptyIcon,
              title: widget.emptyTitle,
              subtitle: widget.emptySubtitle,
              color: widget.accentColor,
            )
          else
            _ScrollableList(
              listHeight: widget.listHeight,
              child: widget.child,
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onPressed;
  final bool disabled;

  const _AddButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: disabled ? null : onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: disabled ? Colors.grey.shade100 : color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: disabled ? Colors.grey.shade300 : color.withOpacity(0.30),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded,
                size: 15, color: disabled ? Colors.grey.shade400 : color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: disabled ? Colors.grey.shade400 : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: color.withOpacity(0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: color.withOpacity(0.55)),
          ),
          const SizedBox(height: 14),
          Text(title,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569))),
          const SizedBox(height: 6),
          Text(subtitle,
              style: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _GlobeTile extends StatelessWidget {
  final Map<String, dynamic> globe;
  const _GlobeTile({required this.globe});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB).withOpacity(0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.public_rounded,
              color: Color(0xFF2563EB), size: 20),
        ),
        title: Text(
          globe['name'] ?? 'Unnamed Globe',
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B)),
        ),
        subtitle: Text(
          'ID: ${globe['globeId']?.toString() ?? '—'} · ${globe['state']?.toString() ?? 'factory'}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        ),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: Color(0xFFCBD5E1), size: 20),
        onTap: () {},
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  final Map<String, dynamic> group;
  final List<Map<String, dynamic>> myGlobes;
  const _GroupTile({required this.group, required this.myGlobes});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF8FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9E3FF)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF7C3AED).withOpacity(0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.workspaces_rounded,
              color: Color(0xFF7C3AED), size: 20),
        ),
        title: Text(
          group['name'] ?? 'Unnamed Group',
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B)),
        ),
        subtitle: Text(
          'Group ID: ' + (group['groupId']?.toString() ?? '—'),
          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        ),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: Color(0xFFCBD5E1), size: 20),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ManageGroupScreen(
                group: group,
                myGlobes: myGlobes,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ScrollableList extends StatefulWidget {
  final double listHeight;
  final Widget child;
  const _ScrollableList({required this.listHeight, required this.child});

  @override
  State<_ScrollableList> createState() => _ScrollableListState();
}

class _ScrollableListState extends State<_ScrollableList> {
  final ScrollController _ctrl = ScrollController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.listHeight),
      child: SingleChildScrollView(
        controller: _ctrl,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: widget.child,
      ),
    );
  }
}
