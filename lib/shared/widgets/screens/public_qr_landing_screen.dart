import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/config/env.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// Public landing screen displayed when a QR code or web link is opened inside the app.
/// Fetches authoritative records live from Supabase RPCs instead of trusting URL query params.
class PublicQrLandingScreen extends ConsumerStatefulWidget {
  const PublicQrLandingScreen({
    super.key,
    required this.type,
    required this.id,
    this.queryParams = const {},
  });

  final String type;
  final String id;
  final Map<String, String> queryParams;

  @override
  ConsumerState<PublicQrLandingScreen> createState() =>
      _PublicQrLandingScreenState();
}

class _PublicQrLandingScreenState extends ConsumerState<PublicQrLandingScreen> {
  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _record;

  @override
  void initState() {
    super.initState();
    _fetchLiveRecord();
  }

  @override
  void didUpdateWidget(covariant PublicQrLandingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type || oldWidget.id != widget.id) {
      _fetchLiveRecord();
    }
  }

  Future<void> _fetchLiveRecord() async {
    final cleanId = widget.id.trim();
    if (cleanId.isEmpty || !_uuidRegex.hasMatch(cleanId)) {
      if (mounted) {
        setState(() {
          _loading = false;
          _record = null;
          _error = cleanId.isEmpty
              ? 'No record ID was included in this QR code.'
              : 'This QR link contains an invalid identifier and could not be verified.';
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final client = ref.read(supabaseClientProvider);
      dynamic response;
      switch (widget.type) {
        case 'emergency':
          response = await client.rpc<dynamic>(
            'get_emergency_pet_dossier',
            params: {'p_pet_id': cleanId},
          );
          break;
        case 'missing':
          response = await client.rpc<dynamic>(
            'get_public_lost_pet_alert',
            params: {'p_id': cleanId},
          );
          break;
        case 'verify':
          response = await client.rpc<dynamic>(
            'get_public_vaccine_certificate',
            params: {'p_vaccine_id': cleanId},
          );
          break;
        case 'adopt':
          response = await client
              .from('adoption_listings')
              .select(
                'id, name, species, breed, age, gender, location, description, image_url, contact_phone, is_vaccinated, status',
              )
              .eq('id', cleanId)
              .maybeSingle();
          break;
        default:
          throw Exception('Unsupported QR destination type.');
      }

      if (!mounted) return;
      final Object? liveData = response;
      if (liveData is Map) {
        setState(() {
          _record = Map<String, dynamic>.from(liveData);
          _loading = false;
          _error = null;
        });
      } else {
        setState(() {
          _record = null;
          _loading = false;
          _error = 'No matching record was found in the PetConnect registry.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _record = null;
        _loading = false;
        _error =
            'Unable to verify this QR pass right now. Check your connection and retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _appBarTitle,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go(RoutePaths.ownerHome);
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _fetchLiveRecord,
          ),
          IconButton(
            tooltip: 'Share QR Link',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _shareCurrentAlert(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderBanner(context),
                  AppSpacing.vGapMd,
                  if (_loading)
                    _buildLoadingCard(isDark)
                  else if (_error != null || _record == null)
                    _buildErrorCard(context, isDark)
                  else
                    _buildMainCard(context, isDark, _record!),
                  AppSpacing.vGapMd,
                  _buildActionButtons(context),
                  AppSpacing.vGapLg,
                  _buildWebFallbackFooter(context),
                  AppSpacing.vGapXl,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _appBarTitle {
    switch (widget.type) {
      case 'missing':
        return 'Missing Pet Alert';
      case 'emergency':
        return 'Emergency Pass';
      case 'adopt':
        return 'Adoption Profile';
      case 'verify':
        return 'Immunization Verification';
      default:
        return 'PetConnect QR Verification';
    }
  }

  Widget _buildHeaderBanner(BuildContext context) {
    final isLostActive =
        widget.type == 'emergency' && (_record?['is_lost'] == true);
    Color bannerBg;
    Color bannerFg;
    IconData icon;
    String badgeText;
    String subtitle;

    switch (widget.type) {
      case 'missing':
        bannerBg = const Color(0xFF9E3A1C);
        bannerFg = Colors.white;
        icon = Icons.warning_amber_rounded;
        badgeText = 'ACTIVE MISSING PET ALERT';
        subtitle =
            'If spotted or found, please notify the caregiver immediately.';
        break;
      case 'emergency':
        bannerBg = isLostActive
            ? const Color(0xFF9E3A1C)
            : const Color(0xFF92400E);
        bannerFg = Colors.white;
        icon = isLostActive
            ? Icons.warning_amber_rounded
            : Icons.emergency_rounded;
        badgeText = isLostActive
            ? 'LOST MODE ACTIVE — URGENT'
            : 'VERIFIED PET EMERGENCY PASS';
        subtitle = isLostActive
            ? 'This pet is reported lost. Guardian contact is enabled below.'
            : 'Medical summary pulled live from the PetConnect registry.';
        break;
      case 'adopt':
        bannerBg = const Color(0xFF0F4C3A);
        bannerFg = Colors.white;
        icon = Icons.volunteer_activism_rounded;
        badgeText = 'PET ADOPTION INITIATIVE';
        subtitle = 'Live listing from the PetConnect adoption directory.';
        break;
      case 'verify':
      default:
        final verified = _record != null && _error == null;
        bannerBg = verified ? const Color(0xFF0F4C3A) : const Color(0xFF785312);
        bannerFg = Colors.white;
        icon = verified
            ? Icons.verified_user_rounded
            : Icons.info_outline_rounded;
        badgeText = verified
            ? 'REGISTRY-VERIFIED CERTIFICATE'
            : 'VACCINATION VERIFICATION';
        subtitle = verified
            ? 'Confirmed directly against the authoritative PetConnect database.'
            : 'Checking record authenticity against the PetConnect registry.';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bannerBg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: [
          BoxShadow(
            color: bannerBg.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: bannerFg, size: 24),
          ),
          AppSpacing.hGapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  badgeText,
                  style: TextStyle(
                    color: bannerFg,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: bannerFg.withValues(alpha: 0.9),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2420) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
      ),
      child: const Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text('Verifying record with PetConnect registry...'),
        ],
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2420) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
      ),
      child: Column(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 36,
            color: Theme.of(context).colorScheme.error,
          ),
          AppSpacing.vGapSm,
          Text(
            _error ?? 'Record unavailable.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          AppSpacing.vGapMd,
          FilledButton.icon(
            onPressed: _fetchLiveRecord,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry Verification'),
          ),
        ],
      ),
    );
  }

  String _formatRewardDisplay(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('\u20B9') ||
        trimmed.toUpperCase().startsWith('RS') ||
        trimmed.toUpperCase().startsWith('INR')) {
      return trimmed;
    }
    return '\u20B9$trimmed';
  }

  String get _resolvedPhone {
    final rec = _record;
    if (rec == null) return '';
    switch (widget.type) {
      case 'emergency':
        if (rec['phone_shared'] == true && rec['owner_phone'] != null) {
          return rec['owner_phone'].toString().trim();
        }
        return '';
      case 'missing':
      case 'adopt':
        return (rec['contact_phone'] ?? '').toString().trim();
      default:
        return '';
    }
  }

  String get _resolvedPetName {
    final rec = _record;
    if (rec == null) return 'Companion';
    return (rec['pet_name'] ?? rec['name'] ?? 'Companion').toString();
  }

  Widget _buildMainCard(
    BuildContext context,
    bool isDark,
    Map<String, dynamic> rec,
  ) {
    final petName = _resolvedPetName;
    final species = (rec['pet_species'] ?? rec['species'] ?? 'Pet').toString();
    final breed = (rec['pet_breed'] ?? rec['breed'] ?? 'Not specified')
        .toString();
    final location =
        (rec['last_seen_location'] ??
                rec['owner_city'] ??
                rec['location'] ??
                'Not specified')
            .toString();
    final ownerName = (rec['owner_name'] ?? 'Registered Guardian').toString();
    final phone = _resolvedPhone;
    final reward = _formatRewardDisplay(
      (rec['reward_amount'] ?? '').toString(),
    );
    final microchip = (rec['microchip_id'] ?? '').toString();
    final health = (rec['health_status'] ?? '').toString();
    final allergies =
        (rec['allergies'] as List?)
            ?.map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList() ??
        const <String>[];
    final vaxName = (rec['vaccine_name'] ?? '').toString();
    final adminDate = (rec['administered_date'] ?? '')
        .toString()
        .split('T')
        .first;
    final nextDue = (rec['next_due_date'] ?? '').toString().split('T').first;
    final batch = (rec['batch_number'] ?? '').toString();
    final doctor = (rec['administered_by'] ?? rec['clinic_name'] ?? '')
        .toString();
    final digest = (rec['verification_hash'] ?? '').toString();
    final description = (rec['description'] ?? '').toString();
    final age = (rec['age'] ?? '').toString();
    final imgUrl = (rec['pet_image_url'] ?? rec['image_url'] ?? '').toString();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2420) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0xFFE2E8F0),
                ),
                clipBehavior: Clip.antiAlias,
                child:
                    imgUrl.isNotEmpty &&
                        (imgUrl.startsWith('http://') ||
                            imgUrl.startsWith('https://'))
                    ? Image.network(
                        imgUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _buildAvatarFallback(petName),
                      )
                    : _buildAvatarFallback(petName),
              ),
              AppSpacing.hGapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      petName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$species \u2022 $breed',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                    ),
                    if (widget.id.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${widget.id.length > 12 ? widget.id.substring(0, 12) : widget.id}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontFamily: 'monospace',
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          if (reward.isNotEmpty) ...[
            AppSpacing.vGapMd,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.stars_rounded,
                    color: Color(0xFFB45309),
                    size: 22,
                  ),
                  AppSpacing.hGapSm,
                  Expanded(
                    child: Text(
                      'GUARANTEED REWARD: $reward',
                      style: const TextStyle(
                        color: Color(0xFF78350F),
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          AppSpacing.vGapMd,
          const Divider(),
          AppSpacing.vGapSm,

          if (widget.type == 'missing') ...[
            _buildDataRow(
              context,
              'Last Seen Location',
              location,
              Icons.location_on_outlined,
            ),
            _buildDataRow(
              context,
              'Guardian / Owner',
              ownerName,
              Icons.person_outline,
            ),
            if (phone.isNotEmpty)
              _buildDataRow(
                context,
                'Emergency Phone',
                phone,
                Icons.phone_outlined,
              ),
            if (description.isNotEmpty)
              _buildDataRow(
                context,
                'Details',
                description,
                Icons.notes_outlined,
              ),
          ] else if (widget.type == 'emergency') ...[
            if (microchip.isNotEmpty)
              _buildDataRow(context, 'Microchip ID', microchip, Icons.memory),
            if (health.isNotEmpty)
              _buildDataRow(
                context,
                'Health Status',
                health,
                Icons.favorite_outline,
              ),
            if (allergies.isNotEmpty)
              _buildDataRow(
                context,
                'Allergies',
                allergies.join(', '),
                Icons.warning_amber_rounded,
              ),
            _buildDataRow(
              context,
              'Registered City',
              location,
              Icons.location_on_outlined,
            ),
            _buildDataRow(
              context,
              'Emergency Contact',
              phone.isNotEmpty
                  ? '$ownerName ($phone)'
                  : '$ownerName (Phone hidden for privacy)',
              Icons.contact_phone_outlined,
            ),
          ] else if (widget.type == 'adopt') ...[
            if (age.isNotEmpty)
              _buildDataRow(context, 'Age', age, Icons.cake_outlined),
            _buildDataRow(
              context,
              'Location',
              location,
              Icons.location_on_outlined,
            ),
            _buildDataRow(
              context,
              'Vaccination',
              rec['is_vaccinated'] == true ? 'Vaccinated' : 'Not yet confirmed',
              Icons.vaccines_outlined,
            ),
            if (description.isNotEmpty)
              _buildDataRow(context, 'Story', description, Icons.pets_outlined),
          ] else if (widget.type == 'verify') ...[
            if (vaxName.isNotEmpty)
              _buildDataRow(
                context,
                'Vaccine Administered',
                vaxName,
                Icons.medication_outlined,
              ),
            if (microchip.isNotEmpty)
              _buildDataRow(context, 'Microchip ID', microchip, Icons.memory),
            if (adminDate.isNotEmpty)
              _buildDataRow(
                context,
                'Administration Date',
                adminDate,
                Icons.event_available_outlined,
              ),
            if (nextDue.isNotEmpty)
              _buildDataRow(
                context,
                'Next Due / Booster',
                nextDue,
                Icons.alarm_outlined,
              ),
            if (batch.isNotEmpty)
              _buildDataRow(
                context,
                'Batch / Lot Number',
                batch,
                Icons.qr_code_2_rounded,
              ),
            if (doctor.isNotEmpty)
              _buildDataRow(
                context,
                'Veterinarian / Clinic',
                doctor,
                Icons.medical_services_outlined,
              ),
            if (digest.isNotEmpty)
              _buildDataRow(
                context,
                'SHA-256 Digest',
                digest.length > 24 ? '${digest.substring(0, 24)}...' : digest,
                Icons.lock_outline_rounded,
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatarFallback(String name) {
    return Container(
      color: const Color(0xFFCBD5E1),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'P',
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildDataRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          AppSpacing.hGapSm,
          Flexible(
            flex: 2,
            child: Text(
              '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(value, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final phone = _resolvedPhone;
    final petName = _resolvedPetName;

    return Column(
      children: [
        if (phone.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F4C3A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.phone_rounded, size: 18),
                  label: const Text('Call Guardian Now'),
                  onPressed: () => ExternalActions.callPhoneNumber(phone),
                ),
              ),
              AppSpacing.hGapSm,
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF127A3E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('WhatsApp'),
                  onPressed: () {
                    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                    final waDigits = digits.length == 10 ? '91$digits' : digits;
                    final msg = Uri.encodeComponent(
                      'Hi, I am contacting you regarding $petName on PetConnect AI!',
                    );
                    ExternalActions.openUrl(
                      'https://wa.me/$waDigits?text=$msg',
                    );
                  },
                ),
              ),
            ],
          ),
          AppSpacing.vGapSm,
        ],
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            icon: const Icon(Icons.open_in_browser_rounded, size: 18),
            label: const Text('Open Web Portal Page'),
            onPressed: _openExternalWebPortal,
          ),
        ),
      ],
    );
  }

  Widget _buildWebFallbackFooter(BuildContext context) {
    return Column(
      children: [
        Text(
          'Protected by PetConnect AI \u2022 Cryptographic Animal Health Network',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Destination: ${Env.webBaseUrl}/${widget.type}/${widget.id}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  void _shareCurrentAlert(BuildContext context) {
    HapticFeedback.lightImpact();
    final url = _buildFullWebUrl();
    final petName = _resolvedPetName;
    ExternalActions.shareText(
      'PetConnect AI ${widget.type} notice for $petName:\n$url',
      subject: 'PetConnect AI Notice: $petName',
    );
  }

  void _openExternalWebPortal() {
    ExternalActions.openUrl(_buildFullWebUrl());
  }

  String _buildFullWebUrl() {
    if (widget.type == 'verify') {
      return '${Env.webBaseUrl}/verify/vaccine/${Uri.encodeComponent(widget.id)}';
    }
    return '${Env.webBaseUrl}/${widget.type}/${Uri.encodeComponent(widget.id)}';
  }
}
