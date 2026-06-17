import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen>
    with TickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final Map<String, Map<String, dynamic>> _childCache = {};

  late AnimationController _fadeController;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();

    _currentUserId = _auth.currentUser?.uid;

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _alertsStream() {
    if (_currentUserId == null) {
      return const Stream.empty();
    }

    return _firestore
        .collection("alerts")
        .where("parent_id", arrayContains: _currentUserId)
        .orderBy("created_at", descending: true)
        .snapshots();
  }

  Future<Map<String, dynamic>> _getChildDetails(String childId) async {
    if (_childCache.containsKey(childId)) {
      return _childCache[childId]!;
    }

    final doc =
    await _firestore.collection("child_details").doc(childId).get();

    final data = doc.data() ?? {};
    _childCache[childId] = data;

    return data;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Alerts"),
        centerTitle: true,
        elevation: 0,
      ),
      body: FadeTransition(
        opacity:
        CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
        child: StreamBuilder<QuerySnapshot>(
          stream: _alertsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return const Center(child: Text("Something went wrong"));
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return _buildEmptyState(isDark);
            }

            final alerts = snapshot.data!.docs;

            return ListView.builder(
              padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: alerts.length,
              itemBuilder: (context, index) {
                final alert =
                alerts[index].data() as Map<String, dynamic>;

                return _AnimatedAlertCard(
                  index: index,
                  childId: alert["child_id"] ?? "",
                  title: alert["title"] ?? "",
                  body: alert["body"] ?? "",
                  type: alert["type"] ?? "",
                  timestamp: alert["created_at"] ?? Timestamp.now(),
                  getChildDetails: _getChildDetails,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 70,
            color: isDark ? Colors.white54 : Colors.black38,
          ),
          const SizedBox(height: 12),
          Text(
            "No Alerts Yet",
            style: TextStyle(
              fontSize: 18,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedAlertCard extends StatefulWidget {
  final int index;
  final String childId;
  final String title;
  final String body;
  final String type;
  final Timestamp timestamp;
  final Future<Map<String, dynamic>> Function(String) getChildDetails;

  const _AnimatedAlertCard({
    required this.index,
    required this.childId,
    required this.title,
    required this.body,
    required this.type,
    required this.timestamp,
    required this.getChildDetails,
  });

  @override
  State<_AnimatedAlertCard> createState() => _AnimatedAlertCardState();
}

class _AnimatedAlertCardState extends State<_AnimatedAlertCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 400 + (widget.index * 60)),
    );

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);

    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: FutureBuilder<Map<String, dynamic>>(
          future: widget.getChildDetails(widget.childId),
          builder: (context, snapshot) {
            final childData = snapshot.data ?? {};
            final childName = childData["name"] ?? "Unknown";
            final photoUrl = childData["photo_url"];

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: isDark
                    ? Colors.grey.shade900
                    : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withOpacity(0.4)
                        : Colors.grey.withOpacity(0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  )
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAvatar(photoUrl),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          childName,
                          style: theme.textTheme.titleMedium!
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.title,
                          style: theme.textTheme.bodyLarge!
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.body,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          DateFormat('dd MMM yyyy • hh:mm a')
                              .format(widget.timestamp.toDate()),
                          style: theme.textTheme.bodySmall!
                              .copyWith(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAvatar(String? url) {
    return CircleAvatar(
      radius: 26,
      backgroundColor: Colors.grey.shade300,
      backgroundImage:
      url != null ? CachedNetworkImageProvider(url) : null,
      child: url == null
          ? const Icon(Icons.person, color: Colors.white)
          : null,
    );
  }
}
