import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class ManageGroupScreen extends StatefulWidget {
  final Map<String, dynamic> group;
  final List<Map<String, dynamic>> myGlobes;

  const ManageGroupScreen({
    super.key,
    required this.group,
    required this.myGlobes,
  });

  @override
  State<ManageGroupScreen> createState() => _ManageGroupScreenState();
}

class _ManageGroupScreenState extends State<ManageGroupScreen> {
  final AuthService _authService = AuthService();
  final ScrollController _globeListScrollCtrl = ScrollController();

  List<Map<String, dynamic>> _linkedGlobes = [];
  bool _isLoadingGlobes = true;
  List<Map<String, dynamic>> _myGlobes = [];

  @override
  void initState() {
    super.initState();
    _loadLinkedGlobes();
    _loadMyGlobes();
  }

  @override
  void dispose() {
    _globeListScrollCtrl.dispose();
    super.dispose();
  }

  int get _groupId => widget.group['groupId'] as int? ?? 0;
  String get _groupName => widget.group['name'] ?? 'Group';

  Future<void> _loadLinkedGlobes() async {
    setState(() => _isLoadingGlobes = true);
    try {
      final linked = await _authService.loadLinkedGlobes(_groupId);
      if (mounted) {
        setState(() {
          _linkedGlobes = linked;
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

  Future<void> _loadMyGlobes() async {

    if (mounted) {
      setState(() {
        _myGlobes = List<Map<String, dynamic>>.from(widget.myGlobes);
      });
    }
  }

  Future<void> _removeGlobeFromGroup(Map<String, dynamic> globe) async {
    await _authService.removeLinkedGlobe(_groupId, globe['globeId'].toString());
    if (mounted) {
      setState(() => _linkedGlobes.remove(globe));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(globe['name'] + ' removed from group'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<bool> _linkGlobe({
    required String guid,
    required String name,
    required bool isOwn,
    String globeId = '',
  }) async {
    try {
      // POST /mobile/groups/{group_id}/devices/by-guid/{device_guid}
      final result = await _authService.linkDeviceToGroup(
        _groupId,
        guid,
      );

      if (!mounted) return false;

      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>? ?? {};
        final linked = data['linked'] == true;
        final pending = data['requestCreated'] == true;

        if (linked) {
          final resolvedId = globeId.isNotEmpty ? globeId : (data['deviceId']?.toString() ?? guid);
          final newGlobe = {
            'name': name,
            'globeId': resolvedId,
            'guid': guid,
            'status': 'linked',
          };
          await _authService.addLinkedGlobe(_groupId, newGlobe);
          if (mounted) setState(() => _linkedGlobes.add(newGlobe));
          return true;
        } else if (pending) {
          final resolvedId = globeId.isNotEmpty ? globeId : (data['deviceId']?.toString() ?? guid);
          final newGlobe = {
            'name': name,
            'globeId': resolvedId,
            'guid': guid,
            'status': 'pending',
          };
          await _authService.addLinkedGlobe(_groupId, newGlobe);
          if (mounted) setState(() => _linkedGlobes.add(newGlobe));
          return true;
        }
      } else {
        _showError(result['error'] ?? 'Failed to link globe');
      }
    } catch (e) {
      _showError('Error: $e');
    }
    return false;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  void _openAddGlobeSheet() {
    // Build set of already-linked globeIds so sheet can disable them
    final alreadyLinkedIds = _linkedGlobes
        .map((g) => g['globeId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddGlobeToGroupSheet(
        groupName: _groupName,
        myGlobes: _myGlobes,
        alreadyLinkedGuids: alreadyLinkedIds,
        onLinkOwn: (globe) async {
          final ok = await _linkGlobe(
            guid: globe['guid'] as String,
            name: globe['name'] as String,
            isOwn: true,
          );
          if (ok && mounted) Navigator.of(context).pop();
        },
        onRequestFriend: (guid, globeId) async {
          final ok = await _linkGlobe(
            guid: guid,
            name: 'Globe $globeId',
            isOwn: false,
          );
          if (ok && mounted) Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withOpacity(0.10),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.workspaces_rounded,
                  color: Color(0xFF7C3AED), size: 16),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _groupName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadLinkedGlobes,
        color: const Color(0xFF7C3AED),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGlobesInGroupSection(),
              const SizedBox(height: 20),
              _buildAutomationsSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlobesInGroupSection() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Text(
                'Globes in group',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF94A3B8),
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),

              GestureDetector(
                onTap: _openAddGlobeSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Add Globe',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_isLoadingGlobes)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CircularProgressIndicator(
                  color: Color(0xFF7C3AED),
                  strokeWidth: 2.5,
                ),
              ),
            )
          else if (_linkedGlobes.isEmpty)
            _EmptyGlobesPlaceholder(onAddGlobe: _openAddGlobeSheet)
          else
          // Scrollable list capped at 280px
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                controller: _globeListScrollCtrl,
                shrinkWrap: true,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _linkedGlobes.length,
                itemBuilder: (context, index) {
                  final globe = _linkedGlobes[index];
                  return _LinkedGlobeTile(
                    globe: globe,
                    onDelete: () => _removeGlobeFromGroup(globe),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAutomationsSection() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Automations',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF94A3B8),
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  // TODO: Add automation
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Automations — coming soon')),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Add Automation',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE9FE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Automations will be used to set scheduled triggers like alarm clocks',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4C1D95),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.construction_rounded,
                        size: 14, color: Color(0xFF7C3AED)),
                    const SizedBox(width: 5),
                    Text(
                      'Auto Routines',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF7C3AED).withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddGlobeToGroupSheet extends StatefulWidget {
  final String groupName;
  final List<Map<String, dynamic>> myGlobes;
  final Set<String> alreadyLinkedGuids;
  final Future<void> Function(Map<String, dynamic>) onLinkOwn;
  final Future<void> Function(String guid, String globeId) onRequestFriend;

  const _AddGlobeToGroupSheet({
    required this.groupName,
    required this.myGlobes,
    required this.alreadyLinkedGuids,
    required this.onLinkOwn,
    required this.onRequestFriend,
  });

  @override
  State<_AddGlobeToGroupSheet> createState() => _AddGlobeToGroupSheetState();
}

class _AddGlobeToGroupSheetState extends State<_AddGlobeToGroupSheet> {
  final _friendGlobeIdCtrl = TextEditingController();
  bool _isLinking = false;
  String? _loadingGuid;

  @override
  void dispose() {
    _friendGlobeIdCtrl.dispose();
    super.dispose();
  }

  bool _isLinked(String globeId) => widget.alreadyLinkedGuids.contains(globeId);

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Text(
                      'Add Globe',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.groupName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              const Divider(color: Color(0xFFF1F5F9)),

              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    const _SheetSectionLabel('Your Globes'),
                    const SizedBox(height: 8),

                    ...widget.myGlobes.map((globe) {
                      final globeId = globe['globeId']?.toString() ?? '';
                      final linked = _isLinked(globeId);
                      final isThis = _loadingGuid == globeId;

                      return _SheetGlobeTile(
                        name: globe['name']?.toString() ?? 'Globe',
                        id: globeId,
                        linked: linked,
                        isLoading: isThis,
                        onAdd: linked
                            ? null
                            : () async {
                          setState(() => _loadingGuid = globeId);
                          await widget.onLinkOwn(globe);
                          if (mounted) setState(() => _loadingGuid = null);
                        },
                      );
                    }),

                    const SizedBox(height: 20),

                    // TODO: Friends Globe
                    const _SheetSectionLabel("Your Friend's Globes"),
                    const SizedBox(height: 8),
                    const Text(
                      "Enter the Globe ID shared by your friend to send a link request.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Globe ID',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _friendGlobeIdCtrl,
                            style: const TextStyle(
                                fontSize: 14, color: Color(0xFF1E293B)),
                            decoration: InputDecoration(
                              hintText: '...',
                              hintStyle: const TextStyle(
                                  color: Color(0xFFCBD5E1), fontSize: 14),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                    color: Color(0xFF6366F1), width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _isLinking
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF6366F1),
                          ),
                        )
                            : GestureDetector(
                          onTap: () async {
                            final id = _friendGlobeIdCtrl.text.trim();
                            if (id.isEmpty) return;
                            setState(() => _isLinking = true);
                            // For friend's globe, the ID is the GUID
                            await widget.onRequestFriend(id, id);
                            if (mounted) {
                              setState(() => _isLinking = false);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 11),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Request',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

class _EmptyGlobesPlaceholder extends StatelessWidget {
  final VoidCallback onAddGlobe;
  const _EmptyGlobesPlaceholder({required this.onAddGlobe});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          const Text(
            'There are no globes\nin this group',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF94A3B8),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: onAddGlobe,
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Add Globe',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkedGlobeTile extends StatelessWidget {
  final Map<String, dynamic> globe;
  final VoidCallback onDelete;

  const _LinkedGlobeTile({required this.globe, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final isPending = globe['status'] == 'pending';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withOpacity(0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.public_rounded,
                color: Color(0xFF7C3AED), size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  globe['name'] ?? 'Globe',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                Text(
                  globe['globeId'] ?? '',
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          if (isPending)
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Pending',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFD97706),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Color(0xFFEF4444), size: 20),
              onPressed: onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}

class _SheetSectionLabel extends StatelessWidget {
  final String text;
  const _SheetSectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Color(0xFF475569),
      ),
    );
  }
}

class _SheetGlobeTile extends StatelessWidget {
  final String name;
  final String id;
  final bool linked;
  final bool isLoading;
  final VoidCallback? onAdd;

  const _SheetGlobeTile({
    required this.name,
    required this.id,
    required this.linked,
    required this.isLoading,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.public_rounded,
              color: Color(0xFF94A3B8), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: linked
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF1E293B),
                  ),
                ),
                Text(id,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF94A3B8))),
              ],
            ),
          ),
          if (linked)
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Added',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF94A3B8),
                ),
              ),
            )
          else if (isLoading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF6366F1),
              ),
            )
          else
            GestureDetector(
              onTap: onAdd,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}