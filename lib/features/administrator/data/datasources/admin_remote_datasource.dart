import 'package:petconnect_ai/core/config/env.dart';
import 'package:petconnect_ai/core/error/exceptions.dart' hide AuthException;
import 'package:petconnect_ai/features/administrator/data/models/admin_article_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/admin_user_entry_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/audit_log_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/platform_report_summary_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/platform_setting_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/security_posture_summary_model.dart';
import 'package:petconnect_ai/features/administrator/data/models/staff_member_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AdminRemoteDataSource {
  Future<List<AuditLogModel>> getAuditLogs();
  Future<AuditLogModel> createAuditLog(AuditLogModel entry);

  Future<List<PlatformSettingModel>> getPlatformSettings();
  Future<PlatformSettingModel> updatePlatformSetting(
    String settingId,
    Map<String, dynamic> value,
  );
  Future<PlatformSettingModel> updatePlatformSettingByKey(
    String settingKey,
    Map<String, dynamic> value,
  );

  Future<List<AdminUserEntryModel>> getAdminUserDirectory();
  Future<AdminUserEntryModel> updateUserRole(String userId, String newRole);
  Future<void> suspendUser(String userId, bool isSuspended);
  Future<void> deleteUser(String userId);
  Future<void> resetUserPassword(String email);
  Future<void> createUserAccount({
    required String email,
    required String fullName,
    required String role,
    required String password,
  });

  // Staff Management
  Future<List<StaffMemberModel>> getStaffMembers();
  Future<StaffMemberModel> saveStaffMember(StaffMemberModel member);
  Future<void> deleteStaffMember(String id);

  // Content Management System (CMS)
  Future<List<AdminArticleModel>> getArticles({String? status});
  Future<AdminArticleModel> saveArticle(AdminArticleModel article);
  Future<void> deleteArticle(String id);

  // Live Database Table Assessment
  Future<Map<String, int>> getDatabaseTableCounts();

  // Moderation
  Future<List<Map<String, dynamic>>> getFlaggedContent();
  Future<void> moderateContent({
    required String contentId,
    required String contentType,
    required String action,
  });

  // Phase 11 — Analytics
  Future<PlatformReportSummaryModel?> getPlatformReports();

  // Phase 12 — Security Hardening
  Future<SecurityPostureSummaryModel> getSecurityPosture();
}

class AdminRemoteDataSourceImpl implements AdminRemoteDataSource {
  const AdminRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<AuditLogModel>> getAuditLogs() async {
    try {
      final response = await _client
          .from('audit_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(200);

      return (response as List)
          .map((json) => AuditLogModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch audit logs: $e');
    }
  }

  @override
  Future<AuditLogModel> createAuditLog(AuditLogModel entry) async {
    try {
      final json = entry.toJson();
      final response = await _client
          .from('audit_logs')
          .insert(json)
          .select()
          .single();
      return AuditLogModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to create audit log: $e');
    }
  }

  @override
  Future<List<PlatformSettingModel>> getPlatformSettings() async {
    try {
      final response = await _client
          .from('platform_settings')
          .select()
          .order('setting_key');

      return (response as List)
          .map(
            (json) =>
                PlatformSettingModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch platform settings: $e');
    }
  }

  @override
  Future<PlatformSettingModel> updatePlatformSetting(
    String settingId,
    Map<String, dynamic> value,
  ) async {
    try {
      final response = await _client
          .from('platform_settings')
          .update({
            'setting_value': value,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', settingId)
          .select()
          .single();
      return PlatformSettingModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to update platform setting: $e');
    }
  }

  @override
  Future<PlatformSettingModel> updatePlatformSettingByKey(
    String settingKey,
    Map<String, dynamic> value,
  ) async {
    try {
      final existing = await _client
          .from('platform_settings')
          .select('id')
          .eq('setting_key', settingKey)
          .maybeSingle();

      if (existing != null) {
        final response = await _client
            .from('platform_settings')
            .update({
              'setting_value': value,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('setting_key', settingKey)
            .select()
            .single();
        return PlatformSettingModel.fromJson(response);
      } else {
        final response = await _client
            .from('platform_settings')
            .insert({
              'setting_key': settingKey,
              'setting_value': value,
              'description':
                  'Configured dynamically via PetConnect AI Admin Portal',
            })
            .select()
            .single();
        return PlatformSettingModel.fromJson(response);
      }
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to update setting by key: $e');
    }
  }

  @override
  Future<List<AdminUserEntryModel>> getAdminUserDirectory() async {
    try {
      final response = await _client
          .from('profiles')
          .select(
            'id, full_name, email, role, avatar_url, is_suspended, created_at, updated_at',
          )
          .order('created_at', ascending: false)
          .limit(200);

      return (response as List)
          .map(
            (json) =>
                AdminUserEntryModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch user directory: $e');
    }
  }

  @override
  Future<AdminUserEntryModel> updateUserRole(
    String userId,
    String newRole,
  ) async {
    try {
      final response = await _client
          .from('profiles')
          .update({
            'role': newRole,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', userId)
          .select('id, full_name, role, avatar_url, created_at, updated_at')
          .single();

      return AdminUserEntryModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to update user role: $e');
    }
  }

  @override
  Future<void> suspendUser(String userId, bool isSuspended) async {
    try {
      await _client
          .from('profiles')
          .update({
            'is_suspended': isSuspended,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', userId);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to update user suspension status: $e');
    }
  }

  @override
  Future<void> deleteUser(String userId) async {
    try {
      await _client.from('profiles').delete().eq('id', userId);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to delete user: $e');
    }
  }

  @override
  Future<void> resetUserPassword(String email) async {
    try {
      const redirectUrl = '${Env.webBaseUrl}/reset-password';
      await _client.auth.resetPasswordForEmail(email, redirectTo: redirectUrl);
    } on AuthException catch (e) {
      throw ServerException(e.message);
    } catch (e) {
      throw ServerException('Failed to send password reset: $e');
    }
  }

  @override
  Future<void> createUserAccount({
    required String email,
    required String fullName,
    required String role,
    required String password,
  }) async {
    // SECURITY: Client-side `auth.signUp()` from an admin device can hijack
    // the active admin session and cannot safely enforce privileged roles.
    // Route user provisioning through a dedicated server-side Edge Function
    // using `auth.admin.createUser` after verifying caller administrator role.
    throw const ServerException(
      'Admin account provisioning requires the server-side admin-create-user Edge Function. '
      'Please invite the user via Supabase Dashboard or deploy the Edge Function first.',
    );
  }

  // Staff Management
  @override
  Future<List<StaffMemberModel>> getStaffMembers() async {
    try {
      final response = await _client
          .from('staff_members')
          .select()
          .order('created_at', ascending: false);

      return (response as List)
          .map(
            (json) => StaffMemberModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      // Fallback query to veterinarian profiles if staff_members table is fresh
      try {
        final profilesRes = await _client
            .from('profiles')
            .select()
            .inFilter('role', ['veterinarian', 'administrator'])
            .limit(50);
        return (profilesRes as List)
            .map(
              (json) => StaffMemberModel.fromJson(json as Map<String, dynamic>),
            )
            .toList();
      } catch (e) {
        return [];
      }
    }
  }

  @override
  Future<StaffMemberModel> saveStaffMember(StaffMemberModel member) async {
    try {
      final json = member.toJson();
      final response = await _client
          .from('staff_members')
          .upsert(json)
          .select()
          .single();
      return StaffMemberModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(e.message);
    } catch (e) {
      throw ServerException('Failed to save staff member: $e');
    }
  }

  @override
  Future<void> deleteStaffMember(String id) async {
    try {
      await _client.from('staff_members').delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw ServerException(e.message);
    } catch (e) {
      throw ServerException('Failed to delete staff member: $e');
    }
  }

  // Content Management System (CMS)
  @override
  Future<List<AdminArticleModel>> getArticles({String? status}) async {
    try {
      var query = _client.from('educational_articles').select();
      if (status != null && status != 'All') {
        query = query.eq('status', status);
      }
      final response = await query
          .order('created_at', ascending: false)
          .limit(100);
      return (response as List)
          .map(
            (json) => AdminArticleModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      try {
        final query = _client.from('community_posts').select();
        final response = await query
            .order('created_at', ascending: false)
            .limit(50);
        return (response as List)
            .map(
              (json) =>
                  AdminArticleModel.fromJson(json as Map<String, dynamic>),
            )
            .toList();
      } catch (e) {
        return [];
      }
    }
  }

  @override
  Future<AdminArticleModel> saveArticle(AdminArticleModel article) async {
    try {
      final json = article.toJson();
      final response = await _client
          .from('educational_articles')
          .upsert(json)
          .select()
          .single();
      return AdminArticleModel.fromJson(response);
    } catch (_) {
      // If educational_articles table differs, fall back to real community_posts columns.
      final userId = _client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) {
        throw const ServerException('Sign in required to publish articles.');
      }
      final response = await _client
          .from('community_posts')
          .upsert({
            if (article.id.isNotEmpty) 'id': article.id,
            'user_id': userId,
            'title': article.title,
            'content': article.content.trim().isNotEmpty
                ? article.content
                : article.summary,
            'category': article.category,
            'created_at': article.createdAt.toIso8601String(),
          })
          .select()
          .single();
      return AdminArticleModel.fromJson(response);
    }
  }

  @override
  Future<void> deleteArticle(String id) async {
    await _client.from('educational_articles').delete().eq('id', id);
  }

  // Live Database Table Assessment
  @override
  Future<Map<String, int>> getDatabaseTableCounts() async {
    final tables = [
      'profiles',
      'pets',
      'appointments',
      'consultations',
      'rescue_missions',
      'lost_pet_alerts',
      'rescue_shelters',
      'audit_logs',
    ];

    final counts = <String, int>{};

    for (final tbl in tables) {
      try {
        final res = await _client
            .from(tbl)
            .select('id')
            .count(CountOption.exact);
        counts[tbl] = res.count;
      } catch (_) {
        counts[tbl] = 0;
      }
    }

    return counts;
  }

  // Moderation
  @override
  Future<List<Map<String, dynamic>>> getFlaggedContent() async {
    try {
      final response = await _client
          .from('community_posts')
          .select('*, profiles:user_id(full_name, email)')
          .eq('is_flagged', true)
          .order('created_at', ascending: false)
          .limit(100);

      return (response as List).map((item) {
        final row = Map<String, dynamic>.from(item as Map);
        final profile = row['profiles'] is Map
            ? Map<String, dynamic>.from(row['profiles'] as Map)
            : null;
        final fullName = (profile?['full_name'] ?? '').toString().trim();
        final email = (profile?['email'] ?? '').toString().trim();
        final author = fullName.isNotEmpty
            ? fullName
            : (email.contains('@') ? email.split('@').first : 'Community User');
        final createdAt = DateTime.tryParse(
          row['created_at']?.toString() ?? '',
        );
        final timeLabel = createdAt != null
            ? createdAt.toLocal().toIso8601String().split('T').first
            : 'Recently';
        return <String, dynamic>{
          ...row,
          'type': 'Post',
          'author': author,
          'author_id': (row['user_id'] ?? '').toString(),
          'time': timeLabel,
          'reason': (row['flag_reason'] ?? 'Flagged for review').toString(),
          'priority': (row['priority'] ?? 'HIGH').toString().toUpperCase(),
          'content': (row['content'] ?? row['title'] ?? '').toString(),
        };
      }).toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch moderation queue: $e');
    }
  }

  @override
  Future<void> moderateContent({
    required String contentId,
    required String contentType,
    required String action,
  }) async {
    try {
      if (action == 'approve') {
        final updated = await _client
            .from('community_posts')
            .update({'is_flagged': false})
            .eq('id', contentId)
            .select('id');
        if ((updated as List).isEmpty) {
          throw const ServerException(
            'Post could not be approved (missing permission or already removed).',
            statusCode: 403,
          );
        }
      } else if (action == 'remove') {
        try {
          await _client.rpc<void>(
            'delete_community_post_admin',
            params: {'post_id': contentId},
          );
        } catch (_) {
          final deleted = await _client
              .from('community_posts')
              .delete()
              .eq('id', contentId)
              .select('id');
          if ((deleted as List).isEmpty) {
            throw const ServerException(
              'Post could not be removed (missing permission or already deleted).',
              statusCode: 403,
            );
          }
        }
      }
    } on ServerException {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerException(e.message);
    } catch (e) {
      throw ServerException('Failed to execute moderation action: $e');
    }
  }

  // Phase 11 — Analytics
  @override
  Future<PlatformReportSummaryModel?> getPlatformReports() async {
    try {
      final response = await _client
          .from('vw_platform_reports')
          .select()
          .maybeSingle();

      if (response != null) {
        return PlatformReportSummaryModel.fromJson(response);
      }
    } catch (_) {}

    // Live table aggregation fallback to prevent "Could not load platform analytics"
    try {
      var totalUsers = 0;
      var totalOwners = 0;
      var totalVets = 0;
      var totalRescuers = 0;
      var totalAdmins = 0;
      var totalAppts = 0;
      var completedAppts = 0;
      var totalScans = 0;
      var totalMissions = 0;
      var totalAlerts = 0;

      try {
        final profiles = await _client.from('profiles').select('role');
        totalUsers = (profiles as List).length;
        for (final p in profiles) {
          final role = (p['role'] ?? '').toString().toLowerCase();
          if (role == 'pet_owner') {
            totalOwners++;
          } else if (role == 'veterinarian') {
            totalVets++;
          } else if (role == 'rescuer') {
            totalRescuers++;
          } else if (role == 'administrator' || role == 'admin') {
            totalAdmins++;
          }
        }
      } catch (_) {}

      try {
        final appts = await _client.from('appointments').select('status');
        totalAppts = (appts as List).length;
        completedAppts = appts.where((a) => a['status'] == 'completed').length;
      } catch (_) {}

      try {
        final scans = await _client
            .from('ai_health_scans')
            .select('id')
            .count(CountOption.exact);
        totalScans = scans.count;
      } catch (_) {}

      try {
        final rescues = await _client
            .from('rescue_missions')
            .select('id')
            .count(CountOption.exact);
        totalMissions = rescues.count;
      } catch (_) {}

      try {
        final alerts = await _client
            .from('lost_pet_alerts')
            .select('id')
            .count(CountOption.exact);
        totalAlerts = alerts.count;
      } catch (_) {}

      var totalConversations = 0;
      try {
        final convs = await _client
            .from('ai_conversations')
            .select('id')
            .count(CountOption.exact);
        totalConversations = convs.count;
      } catch (_) {}

      return PlatformReportSummaryModel(
        reportMonth: DateTime.now(),
        totalUsers: totalUsers,
        totalPetOwners: totalOwners,
        totalVeterinarians: totalVets,
        totalRescuers: totalRescuers,
        totalAdministrators: totalAdmins,
        totalAppointments: totalAppts,
        completedAppointments: completedAppts,
        totalAiConversations: totalConversations,
        totalAiScans: totalScans,
        totalRescueMissions: totalMissions,
        totalLostPetAlerts: totalAlerts,
        refreshedAt: DateTime.now(),
      );
    } catch (e) {
      throw ServerException('Failed to fetch platform reports: $e');
    }
  }

  // Phase 12 — Security Hardening
  @override
  Future<SecurityPostureSummaryModel> getSecurityPosture() async {
    try {
      final response = await _client.rpc<Map<String, dynamic>>(
        'get_security_posture_summary',
      );
      return SecurityPostureSummaryModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch security posture summary: $e');
    }
  }
}
