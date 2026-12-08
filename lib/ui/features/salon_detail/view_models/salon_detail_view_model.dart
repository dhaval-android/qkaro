import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../domain/models/salon.dart';
import '../../live_token_status/view_models/live_token_status_view_model.dart';
import '../../select_services/view_models/select_services_view_model.dart';

final Set<String> _inFlightSalonRefreshes = <String>{};
final Map<String, DateTime> _lastAboutSyncAt = <String, DateTime>{};
final Map<String, DateTime> _lastServicesSyncAt = <String, DateTime>{};
const Duration _backgroundSyncCooldown = Duration(seconds: 30);

String _salonSyncKey(Salon salon) =>
    '${salon.profileId}:${salon.salonUserId.trim().toLowerCase()}:${salon.sequenceNo.trim().toUpperCase()}';

bool _isRecentSync(DateTime? syncedAt) =>
    syncedAt != null &&
    DateTime.now().difference(syncedAt) < _backgroundSyncCooldown;

/// Records that [salon] was just synced from the backend so sibling screens do
/// not fire redundant duplicate background requests immediately afterward.
void markSalonSynced(
  Salon salon, {
  bool about = false,
  bool services = false,
}) {
  final key = _salonSyncKey(salon);
  final now = DateTime.now();
  if (about) {
    _lastAboutSyncAt[key] = now;
  }
  if (services) {
    _lastServicesSyncAt[key] = now;
  }
}

/// Returns `true` when [salon]'s services were freshly synced in this session.
bool wasSalonServicesRecentlySynced(Salon salon) {
  return _isRecentSync(_lastServicesSyncAt[_salonSyncKey(salon)]);
}

bool _isSameSalonIdentity(Salon a, Salon b) {
  if (a.profileId > 0 && b.profileId > 0) {
    return a.profileId == b.profileId;
  }
  final aUser = a.salonUserId.trim().toLowerCase();
  final bUser = b.salonUserId.trim().toLowerCase();
  if (aUser.isNotEmpty && bUser.isNotEmpty) {
    return aUser == bUser;
  }
  final aSeq = a.sequenceNo.trim().toLowerCase();
  final bSeq = b.sequenceNo.trim().toLowerCase();
  return aSeq.isNotEmpty && bSeq.isNotEmpty && aSeq == bSeq;
}

/// Resolves [Salon] details for [salonCode], prioritizing in-memory/offline
/// cache and refreshing both salon details and services silently in the
/// background as soon as the backend responds.
final salonByCodeProvider =
    FutureProvider.family<Salon, String>((ref, salonCode) async {
  final repository = ref.read(salonRepositoryProvider);
  final normalized = salonCode.trim().toUpperCase();

  bool matchesSalon(Salon salon) =>
      salon.sequenceNo.toUpperCase() == normalized ||
      salon.salonUserId.toUpperCase() == normalized ||
      salon.profileId.toString() == salonCode.trim();

  void scheduleBackgroundRefresh(Salon baseline) {
    final refreshKey = _salonSyncKey(baseline);
    final shouldRefreshAbout = !_isRecentSync(_lastAboutSyncAt[refreshKey]);
    final shouldRefreshServices =
        !_isRecentSync(_lastServicesSyncAt[refreshKey]);
    if (!shouldRefreshAbout && !shouldRefreshServices) return;
    if (_inFlightSalonRefreshes.contains(refreshKey)) return;
    _inFlightSalonRefreshes.add(refreshKey);

    Future<void>.microtask(() async {
      try {
        if (!ref.mounted) return;
        final aboutFuture = shouldRefreshAbout
            ? repository.fetchSalonAbout(
                profileId: baseline.profileId > 0 ? baseline.profileId : null,
                salonUserId: baseline.salonUserId,
                sequenceNo: baseline.sequenceNo,
                name: baseline.name,
              )
            : null;
        final servicesFuture = shouldRefreshServices
            ? repository.getSalonServices(
                profileId: baseline.profileId,
                salonUserId: baseline.salonUserId,
                sequenceNo: baseline.sequenceNo,
                forceRefresh: true,
              )
            : null;

        var activeBaseline = baseline;
        if (aboutFuture != null) {
          final refreshed = await aboutFuture;
          if (!ref.mounted) return;
          refreshed.when(
            onSuccess: (freshSalon) {
              markSalonSynced(freshSalon, about: true);
              final currentActive = ref.read(activeSalonProvider);
              if (currentActive == null ||
                  _isSameSalonIdentity(currentActive, freshSalon)) {
                ref.read(activeSalonProvider.notifier).setSalon(freshSalon);
                activeBaseline = freshSalon;
              }
            },
            onFailure: (_) {},
          );
        }

        if (servicesFuture != null) {
          final freshServices = await servicesFuture;
          if (!ref.mounted) return;
          freshServices.when(
            onSuccess: (services) {
              markSalonSynced(activeBaseline, services: true);
              final currentActive = ref.read(activeSalonProvider);
              if (currentActive == null ||
                  _isSameSalonIdentity(currentActive, activeBaseline)) {
                ref
                    .read(selectServicesViewModelProvider.notifier)
                    .applyBackgroundServices(activeBaseline, services);
              }
            },
            onFailure: (_) {},
          );
        }
      } finally {
        _inFlightSalonRefreshes.remove(refreshKey);
      }
    });
  }

  final inMemory = ref.read(activeSalonProvider);
  if (inMemory != null && matchesSalon(inMemory)) {
    scheduleBackgroundRefresh(inMemory);
    return inMemory;
  }

  final cached = await repository.getCachedSalon();
  if (cached != null && matchesSalon(cached)) {
    Future<void>.microtask(() {
      if (!ref.mounted) return;
      ref.read(activeSalonProvider.notifier).setSalon(cached);
    });
    scheduleBackgroundRefresh(cached);
    return cached;
  }

  final result = await repository.fetchSalonAbout(sequenceNo: salonCode.trim());
  return result.when(
    onSuccess: (salon) {
      markSalonSynced(salon, about: true);
      Future<void>.microtask(() {
        if (!ref.mounted) return;
        ref.read(activeSalonProvider.notifier).setSalon(salon);
        if (!wasSalonServicesRecentlySynced(salon)) {
          markSalonSynced(salon, services: true);
          repository
              .getSalonServices(
                profileId: salon.profileId,
                salonUserId: salon.salonUserId,
                sequenceNo: salon.sequenceNo,
                forceRefresh: true,
              )
              .then((res) {
            if (!ref.mounted) return;
            res.when(
              onSuccess: (services) => ref
                  .read(selectServicesViewModelProvider.notifier)
                  .applyBackgroundServices(salon, services),
              onFailure: (_) {
                _lastServicesSyncAt.remove(_salonSyncKey(salon));
              },
            );
          });
        }
      });
      return salon;
    },
    onFailure: (AppException error) => throw error,
  );
});

/// Clears persisted salon, services, & active token data so the user can scan a new salon.
Future<void> resetSavedSalonSession(WidgetRef ref) async {
  _inFlightSalonRefreshes.clear();
  _lastAboutSyncAt.clear();
  _lastServicesSyncAt.clear();
  await ref.read(salonRepositoryProvider).clearSavedSalon();
  ref.read(activeSalonProvider.notifier).clear();
  ref.read(activeTokenBookingProvider.notifier).clear();
  ref.read(selectServicesViewModelProvider.notifier).reset();
  ref.read(liveTokenStatusViewModelProvider.notifier).reset();
}
