import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../services/notification_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/constants.dart';
import '../../widgets/item_image.dart';

class ItemDetailsScreen extends StatefulWidget {
  final ItemModel item;

  const ItemDetailsScreen({super.key, required this.item});

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  bool _actionSent = false;
  bool _actionLoading = false;
  LatLng? _geocodedLocation;
  bool _geocoding = false;
  bool _geocodeApproximate = false;

  // MUBS campus default coordinates (Nakawa, Kampala)
  static final LatLng _mubsCenter = LatLng(0.3363, 32.6247);

  ItemModel get item => widget.item;

  @override
  void initState() {
    super.initState();
    // Auto-geocode text location so a map always shows
    if (item.geoLocation == null &&
        item.location != null &&
        item.location!.trim().isNotEmpty) {
      _geocodeLocation(item.location!.trim());
    }
  }

  Future<void> _geocodeLocation(String address) async {
    if (!mounted) return;
    setState(() => _geocoding = true);
    bool resolved = false;
    try {
      final query = Uri.encodeComponent('$address, Kampala, Uganda');
      final response = await http
          .get(
            Uri.parse(
                'https://nominatim.openstreetmap.org/search?q=$query&format=json&limit=1'),
            headers: {'User-Agent': 'FindITMUBS/1.0 (findit@mubs.ac.ug)'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List<dynamic>;
        if (data.isNotEmpty) {
          final lat = double.tryParse(data[0]['lat'] as String);
          final lon = double.tryParse(data[0]['lon'] as String);
          if (lat != null && lon != null && mounted) {
            setState(() {
              _geocodedLocation = LatLng(lat, lon);
              _geocodeApproximate = false;
            });
            resolved = true;
          }
        }
      }
    } catch (_) {}
    // If we couldn't geocode the specific address, fall back to MUBS campus
    if (!resolved && mounted) {
      setState(() {
        _geocodedLocation = _mubsCenter;
        _geocodeApproximate = true;
      });
    }
    if (mounted) setState(() => _geocoding = false);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final isOwner = authProvider.user?.uid == item.userId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Item Details'),
        actions: [
          if (isOwner)
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                _showOptionsMenu(context);
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            Hero(
              tag: 'item_${item.id}',
              child: ItemImage(
                imageUrl: item.imageUrl,
                height: 300,
                fit: BoxFit.cover,
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),

                  // Poster card
                  _buildPosterCard(context),
                  const SizedBox(height: 16),

                  // Description
                  Text(
                    item.description,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),

                  // Info cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          context,
                          'Status',
                          item.status,
                          item.status == AppConstants.statusLost
                              ? AppTheme.lostColor
                              : AppTheme.foundColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildInfoCard(
                          context,
                          'Location',
                          item.location ?? 'Not specified',
                          AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Contact info card
                  if (item.contactInfo != null)
                    _buildContactCard(context, item.contactInfo!),
                  const SizedBox(height: 16),

                  // Additional details
                  _buildDetailRow(
                    context,
                    Icons.category,
                    'Category',
                    item.category,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    context,
                    Icons.access_time,
                    'Posted on',
                    DateFormat('MMMM d, yyyy \\at h:mm a').format(item.createdAt),
                  ),

                  // Location / Map section — always shown
                  const SizedBox(height: 24),
                  ..._buildLocationSection(context),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                    // Action button — only for non-owners when item is not yet resolved
                    if (!isOwner && !item.isResolved)
                      _actionSent
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.green),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.check_circle,
                                      color: Colors.green, size: 20),
                                  SizedBox(width: 8),
                                  Text('Notification sent to owner',
                                      style:
                                          TextStyle(color: Colors.green)),
                                ],
                              ),
                            )
                          : ElevatedButton.icon(
                              onPressed: _actionLoading
                                  ? null
                                  : () => _showReportDialog(context),
                              icon: _actionLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white),
                                    )
                                  : Icon(
                                      item.status == AppConstants.statusLost
                                          ? Icons.search
                                          : Icons.person_pin,
                                    ),
                              label: Text(
                                item.status == AppConstants.statusLost
                                    ? 'I Found This!'
                                    : 'This is Mine!',
                              ),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 50),
                                backgroundColor:
                                    item.status == AppConstants.statusLost
                                        ? Colors.green
                                        : AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                    const SizedBox(height: 10),
                    // Call button
                    OutlinedButton.icon(
                      onPressed: item.contactInfo != null && item.contactInfo!.trim().isNotEmpty
                          ? () async {
                              final number = item.contactInfo!.trim();
                              final uri = Uri.parse('tel:$number');
                              try {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Cannot dial $number')),
                                  );
                                }
                              }
                            }
                          : null,
                      icon: const Icon(Icons.phone_outlined),
                      label: Text(
                        item.contactInfo != null && item.contactInfo!.trim().isNotEmpty
                            ? 'Call ${item.contactInfo!.trim()}'
                            : 'No contact number',
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
          ),
    );
  }

  void _showReportDialog(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    // Use displayName from userModel, falling back to Firebase Auth itself
    final reporterName = authProvider.userModel?.displayName ??
        authProvider.user?.displayName ??
        'A MUBS user';

    final isLost = item.status == AppConstants.statusLost;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: Icon(
          isLost ? Icons.search : Icons.person_pin,
          color: isLost ? Colors.green : AppTheme.primaryColor,
          size: 36,
        ),
        title: Text(
          isLost ? 'I Found This Item' : 'This Item is Mine',
          textAlign: TextAlign.center,
        ),
        content: Text(
          isLost
              ? '${item.userName} will be notified that you found "${item.title}".'
              : '${item.userName} will be notified that you recognise "${item.title}".',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.black54),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isLost ? Colors.green : AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _sendReport(context, reporterName);
            },
            child: const Text('Notify Now'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendReport(BuildContext context, String reporterName) async {
    setState(() => _actionLoading = true);
    final isLost = item.status == AppConstants.statusLost;
    final notifService = NotificationService();
    try {
      if (isLost) {
        await notifService.notifyItemFound(
            item.userId, item.title, reporterName);
      } else {
        await notifService.notifyItemClaimed(
            item.userId, item.title, reporterName);
      }
      setState(() {
        _actionSent = true;
        _actionLoading = false;
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 10),
                Text('${item.userName} has been notified!'),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (_) {
      setState(() => _actionLoading = false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to send notification. Try again.')),
        );
      }
    }
  }

  Widget _buildPosterCard(BuildContext context) {
    final initials = item.userName.trim().isNotEmpty
        ? item.userName
            .trim()
            .split(' ')
            .take(2)
            .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
            .join()
        : '?';
    final timeAgo = _formatTimeAgo(item.createdAt);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: AppTheme.primaryColor.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppTheme.primaryColor,
            child: Text(
              initials,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.userName,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryColor,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Posted $timeAgo',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondaryColor,
                      ),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: item.status == AppConstants.statusLost
                  ? AppTheme.lostColor.withValues(alpha: 0.12)
                  : AppTheme.foundColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              item.status.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: item.status == AppConstants.statusLost
                    ? AppTheme.lostColor
                    : AppTheme.foundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  Widget _buildInfoCard(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.textSecondaryColor,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(BuildContext context, String contact) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.phone,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contact Poster',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondaryColor,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  contact,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: AppTheme.textSecondaryColor,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodyMedium,
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildLocationSection(BuildContext context) {
    final geo = item.geoLocation;
    final hasGps = geo != null;
    final hasText =
        item.location != null && item.location!.trim().isNotEmpty;
    final mapCenter = hasGps
        ? LatLng(geo.latitude, geo.longitude)
        : _geocodedLocation;

    if (!hasGps && !hasText) return [];

    final sectionTitle = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.map, size: 18, color: AppTheme.primaryColor),
            const SizedBox(width: 6),
            Text(
              hasGps ? 'GPS Location' : 'Location',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
        TextButton.icon(
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Open in Maps'),
          onPressed: hasGps
              ? () => _openInMaps(geo.latitude, geo.longitude)
              : () => _searchOnMaps(item.location!),
        ),
      ],
    );

    // Build map widget if we have coordinates (GPS or geocoded)
    Widget? mapWidget;
    if (mapCenter != null) {
      mapWidget = ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 220,
          child: FlutterMap(
            options: MapOptions(
                center: mapCenter,
                zoom: hasGps ? 16 : 15),
            children: [
              TileLayer(
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.findit.mubs',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: mapCenter,
                    width: 48,
                    height: 48,
                    builder: (ctx) => const Icon(
                      Icons.location_pin,
                      color: Colors.red,
                      size: 48,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    } else if (_geocoding) {
      mapWidget = Container(
        height: 80,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 10),
              Text('Loading map...'),
            ],
          ),
        ),
      );
    }

    if (hasGps) {
      return [
        sectionTitle,
        const SizedBox(height: 8),
        if (geo.address != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              geo.address!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondaryColor,
                  ),
            ),
          ),
        if (mapWidget != null) mapWidget,
      ];
    }

    // Text-only location — show map (if geocoded) + tappable location card
    return [
      sectionTitle,
      const SizedBox(height: 8),
      if (mapWidget != null) ...[
        mapWidget,
        if (_geocodeApproximate)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 13, color: Colors.orange),
                const SizedBox(width: 4),
                Text(
                  'Approximate location — map shows MUBS campus',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.orange.shade700,
                        fontSize: 11,
                      ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
      InkWell(
        onTap: () => _searchOnMaps(item.location!),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: AppTheme.primaryColor.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(Icons.location_on, color: AppTheme.primaryColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.location!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
              const Icon(Icons.chevron_right,
                  color: AppTheme.textSecondaryColor),
            ],
          ),
        ),
      ),
    ];
  }

  void _openInMaps(double lat, double lng) async {
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _searchOnMaps(String query) async {
    final encoded = Uri.encodeComponent(query);
    final uri =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showOptionsMenu(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final itemsProvider = Provider.of<ItemsProvider>(context, listen: false);
    final resolverName =
        authProvider.userModel?.displayName ?? authProvider.user?.email ?? 'Someone';

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            if (!item.isResolved)
              ListTile(
                leading:
                    const Icon(Icons.check_circle, color: AppTheme.successColor),
                title: const Text('Mark as Resolved'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Mark as Resolved'),
                      content: Text(
                          'Confirm that "${item.title}" has been found/returned? The reporter will be notified.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Confirm',
                              style: TextStyle(color: AppTheme.successColor)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    final ok =
                        await itemsProvider.markAsResolved(item, resolverName);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(ok
                            ? '"${item.title}" marked as resolved. Reporter notified!'
                            : 'Failed to mark as resolved'),
                        backgroundColor:
                            ok ? AppTheme.successColor : AppTheme.errorColor,
                      ));
                      if (ok) Navigator.pop(context);
                    }
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete, color: AppTheme.errorColor),
              title: const Text('Delete Item',
                  style: TextStyle(color: AppTheme.errorColor)),
              onTap: () async {
                Navigator.pop(ctx);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Delete Item'),
                    content: Text(
                        'Permanently delete "${item.title}"? This cannot be undone.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Delete',
                            style: TextStyle(color: AppTheme.errorColor)),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  final ok = await itemsProvider.deleteItem(item.id, item.imageUrl);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok
                          ? '"${item.title}" deleted'
                          : 'Failed to delete item'),
                      backgroundColor:
                          ok ? AppTheme.errorColor : AppTheme.errorColor,
                    ));
                    if (ok) Navigator.pop(context);
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}