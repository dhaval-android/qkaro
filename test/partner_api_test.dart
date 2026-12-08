import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:qkaro_salon/app.dart';
import 'package:qkaro_salon/core/di/providers.dart';
import 'package:qkaro_salon/core/error/app_exception.dart';
import 'package:qkaro_salon/core/error/result.dart';
import 'package:qkaro_salon/core/network/api_client.dart';
import 'package:qkaro_salon/core/network/api_endpoints.dart';
import 'package:qkaro_salon/core/notifications/fcm_notification_service.dart';
import 'package:qkaro_salon/core/payment/razorpay_checkout_service.dart';
import 'package:qkaro_salon/core/storage/local_storage_service.dart';
import 'package:qkaro_salon/core/utils/formatters.dart';
import 'package:qkaro_salon/data/models/live_queue_dto.dart';
import 'package:qkaro_salon/data/models/salon_dto.dart';
import 'package:qkaro_salon/data/models/token_booking_dto.dart';
import 'package:qkaro_salon/ui/features/customer_details/view_models/customer_details_view_model.dart';
import 'package:qkaro_salon/ui/features/partner/view_models/partner_dashboard_view_model.dart';
import 'package:qkaro_salon/data/repositories/partner_repository_impl.dart';
import 'package:qkaro_salon/data/repositories/salon_repository_impl.dart';
import 'package:qkaro_salon/data/repositories/token_repository_impl.dart';
import 'package:qkaro_salon/data/services/mock_partner_data_service.dart';
import 'package:qkaro_salon/data/services/mock_salon_data_service.dart';
import 'package:qkaro_salon/data/services/partner_api_service.dart';
import 'package:qkaro_salon/data/services/salon_api_service.dart';
import 'package:qkaro_salon/data/services/token_api_service.dart';
import 'package:qkaro_salon/domain/models/customer_details.dart';
import 'package:qkaro_salon/domain/models/live_queue_status.dart';
import 'package:qkaro_salon/domain/models/partner_owner.dart';
import 'package:qkaro_salon/domain/models/salon.dart';
import 'package:qkaro_salon/domain/models/salon_service.dart';
import 'package:qkaro_salon/domain/models/token_booking.dart';
import 'package:qkaro_salon/ui/core/widgets/operating_hours_field.dart';

typedef _StubHandler = Future<ResponseBody> Function(
  RequestOptions options,
  Map<String, dynamic> body,
);

/// Deterministic [HttpClientAdapter] recording outbound JSON-RPC calls and
/// serving stubbed backend payloads (including real server error envelopes).
class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._handler);

  final _StubHandler _handler;
  final List<({String path, Map<String, dynamic> body})> calls =
      <({String path, Map<String, dynamic> body})>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final raw = options.data;
    final decoded = raw is Map<String, dynamic>
        ? raw
        : (raw is String && raw.isNotEmpty
            ? jsonDecode(raw) as Map<String, dynamic>
            : <String, dynamic>{});
    calls.add((path: options.path, body: decoded));
    return _handler(options, decoded);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, dynamic> payload, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

ApiClient _createClient(_StubHandler handler) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://qkaro.in',
      headers: const <String, dynamic>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );
  dio.httpClientAdapter = _StubHttpClientAdapter(handler);
  return ApiClient(dio: dio);
}

PartnerRepositoryImpl _createRepo(_StubHandler handler) {
  final client = _createClient(handler);
  return PartnerRepositoryImpl(
    apiService: PartnerApiService(apiClient: client),
    mockService: MockPartnerDataService(),
    storageService: LocalStorageService(),
  );
}

const PartnerAccount _sampleAccount = PartnerAccount(
  ownerId: 5,
  profileId: 14,
  sequenceNo: 'QK-00014',
  salonName: 'Maruti Salon',
  ownerName: 'Gopal',
  username: 'maruti@gmail.com',
  mobileNumber: '9876543210',
  address: '123 MG Road, Ahmedabad',
  city: 'Ahmedabad',
  category: SalonCategoryType.unisex,
  authToken: '2884c701e0124445bc53ff0e02d72c57',
);

const PartnerRegistrationRequest _sampleRegistration =
    PartnerRegistrationRequest(
  salonName: 'Maruti Sal',
  ownerName: 'Gopal',
  mobileNumber: '9898012345',
  username: 'maruti_salon',
  password: 'QKaro@2026',
  address: '123 MG Road, Ahmedabad',
  city: 'Ahmedabad',
  category: SalonCategoryType.unisex,
  aboutSalon: 'Unisex hair & beauty salon.',
  weekdayHours: '09:00 AM - 08:00 PM',
  saturdayHours: '09:00 AM - 09:00 PM',
  sundayHours: '10:00 AM - 06:00 PM',
  bankName: 'HDFC Bank',
  bankAccountNumber: '123456789012',
  ifscCode: 'HDFC0001234',
  bannerImageBase64: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Partner API Integration & Error Handling (ApiClient -> Repository)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('Login /api/user/token handles nested success, enrichment, and caching', () async {
      final recorded = <String>[];
      final repo = _createRepo((options, body) async {
        recorded.add(options.path);
        if (options.path == ApiEndpoints.partnerLogin) {
          expect(body['jsonrpc'], '2.0');
          expect(body['params']['login'], 'maruti@gmail.com');
          expect(body['params']['password'], 'maruti');
          return _jsonResponse(<String, dynamic>{
            'jsonrpc': '2.0',
            'id': null,
            'result': <String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'success',
                  'token': 'tok_live_abc123',
                  'uid': 11,
                  'profile_id': 14,
                  'sequence_no': 'QK-00014',
                  'salon_user_id': 'maruti@gmail.com',
                  'name': 'Maruti Salon',
                },
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.salonAboutUs) {
          expect(body['params']['salon_user_id'], 'maruti@gmail.com');
          return _jsonResponse(<String, dynamic>{
            'jsonrpc': '2.0',
            'id': null,
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'about_data': <String, dynamic>{
                  'profile_id': 14,
                  'salon_user_id': 'maruti@gmail.com',
                  'name': 'Maruti Salon Pro',
                  'reference no': 'QK-00014',
                  'address': '123 MG Road, Ahmedabad',
                  'city': 'Ahmedabad',
                  'emergency_phone': '9876543210',
                  'weekday_hours': '09:00 AM - 09:00 PM',
                  'advance_amount': 20.0,
                  'tax_amount': 2.0,
                  'Platform_fee': 1.0,
                },
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final res = await repo.loginOwner(
        usernameOrMobile: 'maruti@gmail.com',
        password: 'maruti',
        keepRegistered: true,
      );

      expect(res, isA<Success<PartnerAccount>>());
      final account = (res as Success<PartnerAccount>).data;
      expect(account.authToken, 'tok_live_abc123');
      expect(account.profileId, 14);
      expect(account.sequenceNo, 'QK-00014');
      expect(account.salonName, 'Maruti Salon Pro');
      expect(account.address, '123 MG Road, Ahmedabad');
      expect(account.city, 'Ahmedabad');
      expect(recorded, <String>[
        ApiEndpoints.partnerLogin,
        ApiEndpoints.salonAboutUs,
      ]);
      expect(await repo.getCachedOwner(), isNotNull);

      await repo.logoutOwner();
      expect(await repo.getCachedOwner(), isNull);
    });

    test('Login /api/user/token surfaces Access Denied error cleanly as AuthException', () async {
      final repo = _createRepo((options, body) async {
        return _jsonResponse(<String, dynamic>{
          'jsonrpc': '2.0',
          'id': null,
          'result': <String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'unsuccess',
                'message': 'Login Or Password wrong : Access Denied',
                'user_id': false,
              },
            ],
          },
        });
      });

      final res = await repo.loginOwner(
        usernameOrMobile: 'maruti@gmail.com',
        password: 'wrong',
        keepRegistered: false,
      );

      expect(res, isA<Failure<PartnerAccount>>());
      final error = (res as Failure<PartnerAccount>).error;
      expect(error, isA<AuthException>());
      expect(error.message, 'Login Or Password wrong : Access Denied');
    });

    test('Register /api/qkaro/salon/register sends full payload & handles waiting approval', () async {
      late Map<String, dynamic> capturedRegisterParams;
      final repo = _createRepo((options, body) async {
        if (options.path == ApiEndpoints.salonAboutUs) {
          return _jsonResponse(<String, dynamic>{
            'jsonrpc': '2.0',
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'unsuccess',
                'message': 'Salon profile not found with given id or sequence_no',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerRegister) {
          expect(body['method'], 'call');
          capturedRegisterParams = body['params'] as Map<String, dynamic>;
          return _jsonResponse(<String, dynamic>{
            'jsonrpc': '2.0',
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'message':
                    'Salon registered successfully and is waiting for approval. 24 hours it will be active',
                'salon_data': <String, dynamic>{
                  'profile_id': 7,
                  'sequence_no': 'QK-00007',
                  'salon_name': 'Maruti Sal',
                  'owner_name': 'Gopal',
                  'mobile_number': '9898012345',
                  'city': 'Ahmedabad',
                  'state': 'waiting',
                },
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final regRes = await repo.registerSalon(request: _sampleRegistration);
      expect(regRes, isA<Success<PartnerAccount>>());
      expect(capturedRegisterParams['salon_name'], 'Maruti Sal');
      expect(capturedRegisterParams['owner_name'], 'Gopal');
      expect(capturedRegisterParams['mobile_number'], '9898012345');
      expect(capturedRegisterParams['city'], 'Ahmedabad');
      expect(capturedRegisterParams['bank_name'], 'HDFC Bank');
      expect(capturedRegisterParams['bank_account_number'], '123456789012');
      expect(capturedRegisterParams['ifsc_code'], 'HDFC0001234');
      expect(capturedRegisterParams['about_salon'], 'Unisex hair & beauty salon.');
      expect(capturedRegisterParams['weekday_hours'], '09:00 AM - 08:00 PM');
      expect(capturedRegisterParams['salon_user_id'], 'maruti_salon');
      expect(capturedRegisterParams['password'], 'QKaro@2026');

      final account = (regRes as Success<PartnerAccount>).data;
      expect(account.profileId, 7);
      expect(account.sequenceNo, 'QK-00007');
      expect(account.city, 'Ahmedabad');
      expect(account.accountState, 'waiting');
      expect(
        account.statusMessage,
        contains('waiting for approval'),
      );
    });

    test('Register detects duplicate User ID via pre-check and backend rejection', () async {
      // Case A: User ID already present in /api/qkaro/salon/about/us
      final precheckRepo = _createRepo((options, body) async {
        expect(options.path, ApiEndpoints.salonAboutUs);
        return _jsonResponse(<String, dynamic>{
          'jsonrpc': '2.0',
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'about_data': <String, dynamic>{
                'profile_id': 7,
                'salon_user_id': 'maruti_salon',
                'name': 'Existing Salon',
              },
            },
          ],
        });
      });

      final dupA = await precheckRepo.registerSalon(request: _sampleRegistration);
      expect(dupA, isA<Failure<PartnerAccount>>());
      final errA = (dupA as Failure<PartnerAccount>).error;
      expect(errA, isA<ValidationException>());
      expect(errA.code, 'DUPLICATE_USER_ID');

      // Case B: Backend /register directly rejects duplicate/missing fields
      final backendDupRepo = _createRepo((options, body) async {
        if (options.path == ApiEndpoints.salonAboutUs) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{'result': 'unsuccess', 'message': 'Not found'},
            ],
          });
        }
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'unsuccess',
              'message': 'User ID already exists',
            },
          ],
        });
      });

      final dupB =
          await backendDupRepo.registerSalon(request: _sampleRegistration);
      expect(dupB, isA<Failure<PartnerAccount>>());
      expect((dupB as Failure<PartnerAccount>).error, isA<ValidationException>());
      expect((dupB).error.message, 'User ID already exists');
    });

    test('Service Create / Update / Delete handle payloads and token failures', () async {
      final repo = _createRepo((options, body) async {
        expect(body['method'], 'call');
        final params = body['params'] as Map<String, dynamic>;
        expect(params['token'], _sampleAccount.authToken);

        if (options.path == ApiEndpoints.partnerServiceCreate) {
          expect(params['profile_id'], 14);
          expect(params['price'], 350.0);
          expect(params['approx_time'], 30);
          expect(params['sequence'], 10);
          expect(params['is_active'], true);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'service_data': <String, dynamic>{
                  'id': 7,
                  'name': 'Haircut & Styling',
                  'description': 'Classic haircut with wash and styling',
                  'price': 350.0,
                  'approx_time': 30,
                  'icon': 'fa-scissors',
                  'sequence': 10,
                  'is_active': true,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerServiceUpdate) {
          expect(params['service_id'], 7);
          expect(params['price'], 450.0);
          expect(params['approx_time'], 40);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{'result': 'success'},
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerServiceDelete) {
          expect(params['service_id'], 7);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{'result': 'success'},
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final created = await repo.createPartnerService(
        account: _sampleAccount,
        name: 'Haircut & Styling',
        description: 'Classic haircut with wash and styling',
        iconKey: 'fa-scissors',
        price: 350.0,
        approxTime: 30,
        sequence: 10,
        isActive: true,
      );
      expect(created, isA<Success<SalonService>>());
      expect((created as Success<SalonService>).data.id, '7');
      expect(created.data.priceInr, 350.0);

      final updated = await repo.updatePartnerService(
        account: _sampleAccount,
        service: created.data.copyWithForTest(),
      );
      expect(updated, isA<Success<SalonService>>());
      expect((updated as Success<SalonService>).data.name, 'Premium Haircut');

      final deleted = await repo.deletePartnerService(
        account: _sampleAccount,
        serviceId: '7',
      );
      expect(deleted, isA<Success<void>>());

      // Invalid token failure
      final badTokenRepo = _createRepo((options, body) async {
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'unsuccess',
              'message': 'Invalid User Token',
            },
          ],
        });
      });
      final failRes = await badTokenRepo.deletePartnerService(
        account: _sampleAccount,
        serviceId: '7',
      );
      expect(failRes, isA<Failure<void>>());
      expect((failRes as Failure<void>).error, isA<AuthException>());
      expect(failRes.error.message, 'Invalid User Token');
    });

    test('Details Update, Change Password, Add Gallery & Live Stats work end-to-end', () async {
      final repo = _createRepo((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.partnerSalonUpdate) {
          expect(body['method'], 'call');
          expect(params['token'], _sampleAccount.authToken);
          expect(params['profile_id'], 14);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          expect(params['name'], 'QKaro Luxury Salon');
          expect(params['mobile'], '9876543210');
          expect(params['city'], 'Surat');
          expect(params['bank_name'], 'HDFC Bank');
          expect(params['bank_account_number'], '123456789012');
          expect(params['ifsc_code'], 'HDFC0001234');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'name': 'QKaro Luxury Salon',
                'city': 'Surat',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerChangePassword) {
          expect(body['method'], 'call');
          expect(params['profile_id'], 14);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          expect(params['old_password'], 'kkk');
          expect(params['new_password'], 'ram');
          expect(params['confirm_password'], 'ram');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{'result': 'success'},
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerAddGallery) {
          expect(body['method'], 'call');
          expect(params['profile_id'], 14);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          final imgs = params['images'] as List<dynamic>;
          expect(imgs.length, 1);
          expect(
            (imgs.first as Map<String, dynamic>)['name'],
            'Salon Interior 1',
          );
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{'result': 'success'},
            ],
          });
        }
        if (options.path == ApiEndpoints.liveQueueStatus) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'live_status_data': <dynamic>[
                  <String, dynamic>{
                    'queu_id': 1,
                    'queu_number': '001',
                    'name': 'A',
                    'gender': 'male',
                    'status': 'serving',
                  },
                  <String, dynamic>{
                    'queu_id': 2,
                    'queu_number': '002',
                    'name': 'B',
                    'gender': 'female',
                    'status': 'waiting',
                  },
                  <String, dynamic>{
                    'queu_id': 3,
                    'queu_number': '003',
                    'name': 'C',
                    'gender': 'male',
                    'status': 'completed',
                  },
                ],
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final updatedSalonRes = await repo.updateSalonDetails(
        _sampleAccount.copyWith(
          salonName: 'QKaro Luxury Salon',
          city: 'Surat',
          bankName: 'HDFC Bank',
          bankAccountNumber: '123456789012',
          ifscCode: 'HDFC0001234',
        ),
      );
      expect(updatedSalonRes, isA<Success<PartnerAccount>>());
      expect(
        (updatedSalonRes as Success<PartnerAccount>).data.salonName,
        'QKaro Luxury Salon',
      );
      expect(updatedSalonRes.data.city, 'Surat');
      expect((await repo.getCachedOwner())?.city, 'Surat');
      expect((await repo.getCachedOwner())?.bankName, 'HDFC Bank');

      final pwdRes = await repo.changePassword(
        account: _sampleAccount,
        oldPassword: 'kkk',
        newPassword: 'ram',
        confirmPassword: 'ram',
      );
      expect(pwdRes, isA<Success<void>>());

      final galRes = await repo.addGalleryImages(
        account: _sampleAccount,
        images: const <PartnerGalleryImage>[
          PartnerGalleryImage(name: 'Salon Interior 1', imageBase64: 'AAAA'),
        ],
      );
      expect(galRes, isA<Success<PartnerAccount>>());
      expect(
        (galRes as Success<PartnerAccount>).data.galleryImages.first.name,
        'Salon Interior 1',
      );

      final statsRes = await repo.getDashboardStats(_sampleAccount);
      expect(statsRes, isA<Success<PartnerDashboardStats>>());
      final stats = (statsRes as Success<PartnerDashboardStats>).data;
      expect(stats.activeTokensCount, 2);
      expect(stats.servedTodayCount, 1);
      expect(stats.currentServingToken, '001');
      expect(stats.todayRevenueInr, _sampleAccount.totalAmount);
    });

    test('Transport errors map HTTP 401/404 and timeouts cleanly', () async {
      final repo401 = _createRepo((options, body) async {
        throw DioException(
          requestOptions: options,
          response: Response<dynamic>(
            requestOptions: options,
            statusCode: 401,
            data: <String, dynamic>{'message': 'Unauthorized token'},
          ),
          type: DioExceptionType.badResponse,
        );
      });
      final fail401 = await repo401.updateSalonDetails(_sampleAccount);
      expect(fail401, isA<Failure<PartnerAccount>>());
      expect((fail401 as Failure<PartnerAccount>).error, isA<AuthException>());

      final repoTimeout = _createRepo((options, body) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      });
      final failTimeout = await repoTimeout.changePassword(
        account: _sampleAccount,
        oldPassword: 'a',
        newPassword: 'b',
        confirmPassword: 'b',
      );
      expect(failTimeout, isA<Failure<void>>());
      expect((failTimeout as Failure<void>).error, isA<NetworkException>());
    });

    test('Customer APIs pass profile_id and salon_user_id without needing sequence_no', () async {
      final client = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.salonAboutUs) {
          expect(params['profile_id'], 7);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          expect(params.containsKey('sequence_no'), isFalse);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'about_data': <String, dynamic>{
                  'profile_id': 7,
                  'salon_user_id': 'maruti@gmail.com',
                  'name': 'Probe Salon',
                  'address': '123 MG Road',
                  'emergency_phone': '9876543210',
                  'advance_amount': 10.0,
                  'tax_amount': 1.0,
                  'Platform_fee': 1.0,
                  'total_amount': 12.0,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.salonServices) {
          expect(params['profile_id'], 7);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'service_data': <dynamic>[
                  <String, dynamic>{
                    'id': 1,
                    'icon': 'fa-scissors',
                    'name': 'Haircut',
                    'description': 'Classic cut',
                    'price': 200.0,
                    'approx_time': 25,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.bookTokenWithPayment) {
          expect(params['profile_id'], 7);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          expect(params['advance_amount'], 10.0);
          expect(params['tax_amount'], 1.0);
          expect(params['Platform_fee'], 1.0);
          expect(params['total_amount'], 12.0);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'token_data': <String, dynamic>{
                  'profile_id': 7,
                  'profile_name': 'Desk 1',
                  'queu_id': 101,
                  'queu_number': '001',
                  'visitor_name': 'Gopal',
                  'contact': '9876543210',
                  'age': 28,
                  'gender': 'male',
                  'date': '10:00 AM',
                  'location': '123 MG Road',
                  'emergency_contact': '9876543210',
                  'payment_status': 'paid',
                  'total_paid_amount': 12.0,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.liveQueueStatus) {
          expect(params['profile_id'], 7);
          expect(params['salon_user_id'], 'maruti@gmail.com');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'live_status_data': <dynamic>[
                  <String, dynamic>{
                    'queu_id': 101,
                    'queu_number': '001',
                    'name': 'Gopal',
                    'gender': 'male',
                    'status': 'waiting',
                  },
                ],
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final storage = LocalStorageService();
      final salonRepo = SalonRepositoryImpl(
        apiService: SalonApiService(apiClient: client),
        mockService: MockSalonDataService(),
        storageService: storage,
      );
      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: client),
        mockService: MockSalonDataService(),
        storageService: storage,
      );

      final aboutRes = await salonRepo.fetchSalonAbout(
        sequenceNo: '{"profile_id": 7, "salon_user_id": "maruti@gmail.com"}',
      );
      expect(aboutRes, isA<Success<Salon>>());
      final salon = (aboutRes as Success<Salon>).data;
      expect(salon.profileId, 7);
      expect(salon.salonUserId, 'maruti@gmail.com');

      final servicesRes = await salonRepo.getSalonServices(
        profileId: salon.profileId,
        salonUserId: salon.salonUserId,
      );
      expect(servicesRes, isA<Success<List<SalonService>>>());
      expect((servicesRes as Success<List<SalonService>>).data.length, 1);

      final bookRes = await tokenRepo.bookTokenWithPayment(
        salon: salon,
        customer: const CustomerDetails(
          fullName: 'Gopal',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
        ),
      );
      expect(bookRes, isA<Success<TokenBooking>>());

      final liveRes = await tokenRepo.getLiveQueueStatus(
        salon: salon,
        activeBooking: (bookRes as Success<TokenBooking>).data,
      );
      expect(liveRes, isA<Success<LiveQueueStatus>>());
      expect((liveRes as Success<LiveQueueStatus>).data.entries.length, 1);
    });

    test('Salon Search, Free /book_token, /billing & rajar_salon profile_name work (success & fail)', () async {
      final client = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.salonSearch) {
          final uid = (params['search_key'] ?? params['salon_user_id'])?.toString();
          if (uid == 'missing_salon') {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'unsuccess',
                  'message': 'Profile not found',
                },
              ],
            });
          }
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'profile_data': <String, dynamic>{
                  'id': 9,
                  'name': 'Rejar Salon',
                  'welcome_tag': 'Welcome to Salon',
                  'sequence_no': 'QK-00009',
                  'salon_id': 'rajar_salon',
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.salonAboutUs) {
          expect(params['salon_user_id'], 'rajar_salon');
          expect(params['name'], 'Rejar Salon');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'about_data': <String, dynamic>{
                  'profile_id': 9,
                  'salon_user_id': 'rajar_salon',
                  'name': 'Rejar Salon',
                  'reference no': 'QK-00009',
                  'emergency_phone': '9898654772',
                  'address': 'Ahmedabad',
                  'advance_amount': 0.0,
                  'tax_amount': 0.0,
                  'Platform_fee': 0.0,
                  'total_amount': 0.0,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.bookTokenWithPayment) {
          expect(params['profile_id'], 9);
          expect(params['salon_user_id'], 'rajar_salon');
          expect(params['note'], 'Haircut + Wash');
          expect(params['total_amount'], 0.0);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'token_data': <String, dynamic>{
                  'profile_id': 9,
                  'profile_name': 'Rejar Salon',
                  'queu_id': 55,
                  'queu_number': '005',
                  'visitor_name': 'Ram',
                  'contact': '9876543210',
                  'age': 28,
                  'gender': 'male',
                  'date': '05:00 PM',
                  'location': 'Ahmedabad',
                  'emergency_contact': '9898654772',
                  'payment_status': 'free',
                  'total_paid_amount': 0.0,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerLogin) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'message': 'token Available',
                'token': '0c3585b5ef1847ed95103306738f52a9',
                'user_id': 14,
                'salon_user_id': 'rajar_salon',
                'profile_id': 9,
                'profile_name': 'Rejar Salon',
                'sequence_no': 'QK-00009',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerBilling) {
          expect(body['method'], 'call');
          if (params['token'] == 'bad_tok') {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'unsuccess',
                  'message': 'Invalid User Token',
                },
              ],
            });
          }
          expect(params['profile_id'], 9);
          expect(params['date_range'], 'today');
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'date_range': 'today',
                'summary': <String, dynamic>{
                  'total_billing_payment': 700.0,
                  'reconcile_pending_payment': 200.0,
                  'total_reconcile': 500.0,
                },
                'billing_list': <dynamic>[
                  <String, dynamic>{
                    'id': 1,
                    'queu_number': '005',
                    'visitor_name': 'Ram',
                    'amount': 350.0,
                    'payment_method_name': 'UPI',
                    'status': 'reconciled',
                    'date': 'Today, 05:00 PM',
                  },
                ],
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final storage = LocalStorageService();
      final salonRepo = SalonRepositoryImpl(
        apiService: SalonApiService(apiClient: client),
        mockService: MockSalonDataService(),
        storageService: storage,
      );
      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: client),
        mockService: MockSalonDataService(),
        storageService: storage,
      );
      final partnerRepo = PartnerRepositoryImpl(
        apiService: PartnerApiService(apiClient: client),
        mockService: MockPartnerDataService(),
        storageService: storage,
      );

      // Lookup by salon_user_id resolves /search -> /about/us -> customer /book_token/with/payment
      final resolved = await salonRepo.fetchSalonAbout(sequenceNo: 'rajar_salon');
      expect(resolved, isA<Success<Salon>>());
      final rajarSalon = (resolved as Success<Salon>).data;
      expect(rajarSalon.name, 'Rejar Salon');
      expect(rajarSalon.totalAmount, 0.0);

      final freeBooking = await tokenRepo.bookTokenWithPayment(
        salon: rajarSalon,
        customer: const CustomerDetails(
          fullName: 'Ram',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
          note: 'Haircut + Wash',
        ),
      );
      expect(freeBooking, isA<Success<TokenBooking>>());
      expect((freeBooking as Success<TokenBooking>).data.queuNumber, '005');

      // Search failure test
      await expectLater(
        () => SalonApiService(apiClient: client).searchSalon('missing_salon'),
        throwsA(isA<NotFoundException>()),
      );

      // rajar_salon login & billing success + invalid token failure
      final loginRes = await partnerRepo.loginOwner(
        usernameOrMobile: 'rajar_salon',
        password: '30101992@Love',
        keepRegistered: false,
      );
      expect(loginRes, isA<Success<PartnerAccount>>());
      final owner = (loginRes as Success<PartnerAccount>).data;
      expect(owner.salonName, 'Rejar Salon');
      expect(owner.profileId, 9);

      final billRes = await partnerRepo.getBilling(account: owner);
      expect(billRes, isA<Success<PartnerBillingReport>>());
      final report = (billRes as Success<PartnerBillingReport>).data;
      expect(report.summary.totalBillingPayment, 700.0);
      expect(report.summary.totalReconcile, 500.0);
      expect(report.entries.length, 1);
      expect(report.entries.first.customerName, 'Ram');

      final badBill = await partnerRepo.getBilling(
        account: owner.copyWith(authToken: 'bad_tok'),
      );
      expect(badBill, isA<Failure<PartnerBillingReport>>());
      expect((badBill as Failure<PartnerBillingReport>).error, isA<AuthException>());
    });
  });

  group('Partner Auth & Registration Failure UI Flows', () {
    testWidgets('Displays login failure, duplicate User ID error, and pending approval dialog', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _createRepo((options, body) async {
        if (options.path == ApiEndpoints.partnerLogin) {
          return _jsonResponse(<String, dynamic>{
            'result': <String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'unsuccess',
                  'message': 'Login Or Password wrong : Access Denied',
                  'user_id': false,
                },
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.salonAboutUs) {
          final uname =
              (body['params'] as Map<String, dynamic>)['salon_user_id']
                  ?.toString();
          if (uname == 'existing_user') {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'success',
                  'about_data': <String, dynamic>{
                    'profile_id': 7,
                    'salon_user_id': 'existing_user',
                    'name': 'Existing Salon',
                  },
                },
              ],
            });
          }
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'unsuccess',
                'message': 'Salon profile not found with given id or sequence_no',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerRegister) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'message':
                    'Salon registered successfully and is waiting for approval. 24 hours it will be active',
                'salon_data': <String, dynamic>{
                  'profile_id': 9,
                  'sequence_no': 'QK-00009',
                  'state': 'waiting',
                },
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerRepositoryProvider.overrideWithValue(repo),
          ],
          child: const QKaroSalonApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate to Partner Login and trigger Access Denied error
      await tester.tap(find.text('Salon Owner? Register Here'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 9876543210 or salon_id'),
        'maruti@gmail.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your password'),
        'wrong_pass',
      );
      await tester.tap(find.text('Login to Dashboard'));
      await tester.pumpAndSettle();

      expect(
        find.text('Login Or Password wrong : Access Denied'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Navigate to Partner Registration and trigger duplicate User ID error
      await tester.ensureVisible(find.text('Salon Owner? Register your Salon'));
      await tester.tap(find.text('Salon Owner? Register your Salon'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Looks Unisex Salon & Spa'),
        'Test Salon',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Rajesh Patel'),
        'Rajesh Patel',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '9898012345'),
        '9898012345',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., rajesh_salon'),
        'existing_user',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create secure password'),
        'QKaro@2026',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm your password'),
        'QKaro@2026',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Shop / Unit No., Building Name, Street, Landmark, Area & PIN code',
        ),
        '123 MG Road, Ahmedabad',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Ahmedabad'),
        'Ahmedabad',
      );
      await tester.pump();

      final scrollFinder = find.byType(SingleChildScrollView);
      await tester.drag(scrollFinder, const Offset(0, -900));
      await tester.pump();
      await tester.drag(scrollFinder, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit & Next'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('User ID "existing_user" is already registered'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Change User ID to a fresh one and advance to Step 2
      await tester.drag(scrollFinder, const Offset(0, 900));
      await tester.pump();
      await tester.drag(scrollFinder, const Offset(0, 500));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., rajesh_salon'),
        'fresh_salon_09',
      );
      await tester.pump();
      await tester.drag(scrollFinder, const Offset(0, -900));
      await tester.pump();
      await tester.drag(scrollFinder, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit & Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Operating Hours'), findsOneWidget);
      await tester.ensureVisible(find.text('Submit Registration'));
      await tester.tap(find.text('Submit Registration'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Shows server pending-approval dialog cleanly and routes back to login
      expect(find.text('Registration Pending Approval'), findsOneWidget);
      expect(find.textContaining('fresh_salon_09'), findsOneWidget);
      expect(find.textContaining('QK-00009'), findsNothing);
      await tester.tap(find.text('Back to Login'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Salon Owner Login'), findsOneWidget);
    });

    testWidgets('OperatingHoursField opens From and To time picker dialogs and toggles closed', (tester) async {
      final controller = TextEditingController(text: '09:00 AM - 08:00 PM');
      addTearDown(controller.dispose);

      expect(
        OperatingHoursField.formatTimeOfDay(const TimeOfDay(hour: 9, minute: 0)),
        '09:00 AM',
      );
      expect(
        OperatingHoursField.formatTimeOfDay(const TimeOfDay(hour: 20, minute: 30)),
        '08:30 PM',
      );
      final parsed = OperatingHoursField.parseRange('10:15 AM - 09:45 PM');
      expect(parsed.from, const TimeOfDay(hour: 10, minute: 15));
      expect(parsed.to, const TimeOfDay(hour: 21, minute: 45));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: OperatingHoursField(
                label: 'Mon - Fri Hours',
                controller: controller,
              ),
            ),
          ),
        ),
      );

      expect(find.text('09:00 AM'), findsOneWidget);
      expect(find.text('08:00 PM'), findsOneWidget);

      // Tap From -> opens TimePickerDialog with From Time header
      await tester.tap(find.text('09:00 AM'));
      await tester.pumpAndSettle();
      expect(find.text('Mon - Fri Hours • From Time'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(controller.text, '09:00 AM - 08:00 PM');

      // Tap To -> opens TimePickerDialog with To Time header
      await tester.tap(find.text('08:00 PM'));
      await tester.pumpAndSettle();
      expect(find.text('Mon - Fri Hours • To Time'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Toggle Mark Closed -> Closed -> Set Hours
      await tester.tap(find.text('Mark Closed'));
      await tester.pumpAndSettle();
      expect(controller.text, 'Closed');
      expect(find.text('Closed (Tap to set opening hours)'), findsOneWidget);

      await tester.tap(find.text('Set Hours'));
      await tester.pumpAndSettle();
      expect(controller.text, '09:00 AM - 08:00 PM');
    });

    test('searchSalons parses single map and list responses cleanly', () async {
      final listClient = _createClient((options, body) async {
        expect(options.path, ApiEndpoints.salonSearch);
        expect(body['method'], 'call');
        final params = body['params'] as Map<String, dynamic>;
        expect(params['search_key'], 'Ahmedabad');
        expect(params['page'], 1);
        expect(params['limit'], 10);
        return _jsonResponse(<String, dynamic>{
          'result': <String, dynamic>{
            'success': true,
            'profile_data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 2,
                'name': 'Maruti Salon',
                'welcome_tag': 'Welcome to Salon',
                'sequence_no': 'QK-00002',
                'salon_user_id': 'maruti@gmail.com',
                'city': 'Ahmedabad',
              },
              <String, dynamic>{
                'id': 14,
                'name': 'QKaro Luxury Salon',
                'welcome_tag': 'Luxury Care',
                'sequence_no': 'QK-00014',
                'salon_user_id': 'rahul_salon',
                'city': 'Ahmedabad',
              },
            ],
          },
        });
      });

      final matches =
          await SalonApiService(apiClient: listClient).searchSalons('Ahmedabad');
      expect(matches, hasLength(2));
      expect(matches.first.city, 'Ahmedabad');
      expect(matches.last.salonUserId, 'rahul_salon');
      expect(matches.last.toDomain().preferredLookup, 'rahul_salon');
    });

    test('searchSalons forwards search_key, page, and limit for pagination', () async {
      final capturedRequests = <Map<String, dynamic>>[];
      final pagedClient = _createClient((options, body) async {
        expect(options.path, ApiEndpoints.salonSearch);
        expect(body['method'], 'call');
        final params = body['params'] as Map<String, dynamic>;
        capturedRequests.add(params);
        final page = params['page'] as int;
        return _jsonResponse(<String, dynamic>{
          'result': <String, dynamic>{
            'result': 'success',
            'profile_data': page == 1
                ? <Map<String, dynamic>>[
                    for (int i = 1; i <= 5; i++)
                      <String, dynamic>{
                        'profile_id': i,
                        'salon_user_id': 'zundal_salon_$i',
                        'name': 'Zundal Salon $i',
                        'city': 'Zundal',
                      },
                  ]
                : <Map<String, dynamic>>[
                    <String, dynamic>{
                      'profile_id': 6,
                      'salon_user_id': 'zundal_salon_6',
                      'name': 'Zundal Salon 6',
                      'city': 'Zundal',
                    },
                  ],
          },
        });
      });

      final service = SalonApiService(apiClient: pagedClient);
      final page1 = await service.searchSalons('zundal', page: 1, limit: 10);
      final page2 = await service.searchSalons('zundal', page: 2, limit: 10);

      expect(capturedRequests, hasLength(2));
      expect(capturedRequests[0]['search_key'], 'zundal');
      expect(capturedRequests[0]['page'], 1);
      expect(capturedRequests[0]['limit'], 10);
      expect(capturedRequests[1]['search_key'], 'zundal');
      expect(capturedRequests[1]['page'], 2);
      expect(capturedRequests[1]['limit'], 10);
      expect(page1, hasLength(5));
      expect(page2, hasLength(1));
      expect(page2.first.salonUserId, 'zundal_salon_6');
    });

    test('Booking services serialize cleanly, owner token uses empty map, and open status evaluates', () async {
      expect(serializeBookingServices(const <SalonService>[]), <String, dynamic>{});
      expect(
        serializeBookingServices(const <SalonService>[
          SalonService(
            id: '5',
            name: 'Hair Cut',
            description: 'Classic cut',
            iconKey: 'fa-scissors',
          ),
        ]),
        <Map<String, dynamic>>[
          <String, dynamic>{'id': 5, 'name': 'Hair Cut'},
        ],
      );

      expect(
        Formatters.evaluateSalonOpenStatus(
          '09:00 AM - 08:00 PM',
          now: DateTime(2026, 12, 3, 14, 0),
        ),
        SalonOpenStatus.open,
      );
      expect(
        Formatters.evaluateSalonOpenStatus(
          '09:00 AM - 08:00 PM',
          now: DateTime(2026, 12, 3, 19, 30),
        ),
        SalonOpenStatus.closingSoon,
      );
      expect(
        Formatters.evaluateSalonOpenStatus(
          '09:00 AM - 08:00 PM',
          now: DateTime(2026, 12, 3, 21, 0),
        ),
        SalonOpenStatus.alreadyClosed,
      );
      expect(
        Formatters.evaluateSalonOpenStatus(
          'Closed',
          now: DateTime(2026, 12, 3, 12, 0),
        ),
        SalonOpenStatus.alreadyClosed,
      );

      final ownerBookClient = _createClient((options, body) async {
        expect(options.path, ApiEndpoints.bookToken);
        final params = body['params'] as Map<String, dynamic>;
        expect(params['status'], 'temporary');
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'token_data': <String, dynamic>{
                'queu_id': params['services'] is List ? 92 : 91,
                'queu_number': params['services'] is List ? '012' : '011',
                'visitor_name': params['name'],
                'contact': params['phone'],
                'gender': params['gender'],
                'age': params['age'],
                'note': params['note'] ?? '',
                'status': 'temporary',
                'services': params['services'],
              },
            },
          ],
        });
      });

      final partnerApi = PartnerApiService(apiClient: ownerBookClient);
      final entry = await partnerApi.createOwnerToken(
        profileId: 14,
        salonUserId: 'maruti@gmail.com',
        customer: const CustomerDetails(
          fullName: 'Walk-In Guest',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
        ),
      );
      expect(entry.queuId, 91);
      expect(entry.queuNumber, '011');
      expect(entry.status, 'waiting');

      final entryWithServices = await partnerApi.createOwnerToken(
        profileId: 24,
        salonUserId: 'rahul_salon',
        customer: const CustomerDetails(
          fullName: 'Ram',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
          note: 'abc , pqr',
        ),
        selectedServices: const <SalonService>[
          SalonService(
            id: '8',
            name: 'HC',
            description: 'Cut',
            iconKey: 'fa-scissors',
          ),
          SalonService(
            id: '9',
            name: 'Color',
            description: 'Color',
            iconKey: 'fa-spa',
          ),
        ],
      );
      expect(entryWithServices.queuId, 92);
      expect(entryWithServices.name, 'Ram');
      expect(entryWithServices.note, 'abc , pqr');

      final rawDtoParams = const BookTokenRequestDto(
        profileId: 24,
        salonUserId: 'rahul_salon',
        customer: CustomerDetails(
          fullName: 'Ram',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
          note: 'abc , pqr',
        ),
        selectedServices: <SalonService>[
          SalonService(
            id: '8',
            name: 'HC',
            description: 'Cut',
            iconKey: 'fa-scissors',
          ),
          SalonService(
            id: '9',
            name: 'Color',
            description: 'Color',
            iconKey: 'fa-spa',
          ),
        ],
      ).toParams();
      expect(rawDtoParams, <String, dynamic>{
        'profile_id': 24,
        'salon_user_id': 'rahul_salon',
        'name': 'Ram',
        'phone': '9876543210',
        'gender': 'male',
        'age': 28,
        'note': 'abc , pqr',
        'status': 'temporary',
        'total_duration': 0,
        'services': <Map<String, dynamic>>[
          <String, dynamic>{'id': 8, 'name': 'HC'},
          <String, dynamic>{'id': 9, 'name': 'Color'},
        ],
      });
    });

    test('QueueTokenStatus maps waiting/running/visited/cancelled & partner status API sends exact params', () async {
      expect(QueueTokenStatus.fromApi('waiting'), QueueTokenStatus.waiting);
      expect(QueueTokenStatus.fromApi('running'), QueueTokenStatus.running);
      expect(QueueTokenStatus.fromApi('visited'), QueueTokenStatus.visited);
      expect(QueueTokenStatus.fromApi('cancelled'), QueueTokenStatus.cancelled);

      final client = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.liveQueueStatus) {
          return _jsonResponse(<String, dynamic>{
            'result': <String, dynamic>{
              'success': true,
              'live_status_data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'queu_id': 39,
                  'queu_number': '001',
                  'name': 'Rahul Sharma',
                  'gender': 'male',
                  'status': 'running',
                },
                <String, dynamic>{
                  'queu_id': 40,
                  'queu_number': '002',
                  'name': 'Gopal Verma',
                  'gender': 'male',
                  'status': 'waiting',
                },
                <String, dynamic>{
                  'queu_id': 41,
                  'queu_number': '003',
                  'name': 'Shyam Desai',
                  'gender': 'male',
                  'status': 'visited',
                },
                <String, dynamic>{
                  'queu_id': 42,
                  'queu_number': '004',
                  'name': 'Amit Shah',
                  'gender': 'male',
                  'status': 'cancelled',
                },
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.partnerTokenStatusUpdate) {
          expect(options.path, '/api/qkaro/queu/status/update');
          expect(body['method'], 'call');
          expect(params['token'], 'tok_123');
          expect(params['queu_id'], 83);
          expect(params['status'], 'visited');
          return _jsonResponse(<String, dynamic>{
            'jsonrpc': '2.0',
            'id': null,
            'result': <Map<String, dynamic>>[
              <String, dynamic>{
                'result': 'success',
                'message': 'Token status updated to visited.',
                'token_data': <String, dynamic>{
                  'queu_id': 83,
                  'queu_number': '001',
                  'name': 'Ram',
                  'status': 'visited',
                },
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final api = PartnerApiService(apiClient: client);
      final stats = await api.fetchDashboardStats(
        profileId: 9,
        salonUserId: 'rajar_salon',
        totalFeePerToken: 12.0,
      );
      expect(stats.currentServingToken, '001');
      expect(stats.activeTokensCount, 2); // waiting + running only
      expect(stats.servedTodayCount, 1); // visited only (excludes cancelled)

      final updated = await api.updateTokenStatus(
        authToken: 'tok_123',
        queuId: 83,
        status: QueueTokenStatus.visited,
      );
      expect(updated, isNotNull);
      expect(updated!.queuId, 83);
      expect(updated.queuNumber, '001');
      expect(updated.name, 'Ram');
      expect(updated.status, 'visited');
    });

    test(
        'CustomerDetailsViewModel creates server order first, launches Razorpay with order_id, and calls payment_status on both success and failure',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final bookingCalls = <Map<String, dynamic>>[];
      final paymentStatusBodies = <Map<String, dynamic>>[];

      final apiClient = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.bookTokenWithPayment) {
          bookingCalls.add(params);
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'order_id': 'order_U7y5jyTqynVdJd',
                'token_data': <String, dynamic>{
                  'profile_id': 14,
                  'profile_name': 'QKaro Luxury Salon',
                  'queu_id': 109,
                  'queu_number': '012',
                  'visitor_name': params['name'],
                  'contact': params['phone'],
                  'age': params['age'],
                  'gender': params['gender'],
                  'date': '04:30 PM',
                  'location': 'Ahmedabad',
                  'emergency_contact': '9876543210',
                  'payment_status': 'pending',
                  'total_paid_amount': params['total_amount'],
                },
              },
            ],
          });
        }
        expect(options.path, ApiEndpoints.bookTokenPaymentStatus);
        paymentStatusBodies.add(body);
        final status = (params['status'] as String?) ?? '';
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'message': status == 'success'
                  ? 'Payment verified successfully.'
                  : 'Payment marked failed on server.',
              'token_data': <String, dynamic>{
                'queu_id': params['queu_id'],
                'razorpay_order_id': params['razorpay_order_id'],
                'razorpay_payment_id': params['razorpay_payment_id'],
                'payment_status': status == 'success' ? 'paid' : 'failed',
              },
            },
          ],
        });
      });

      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: LocalStorageService(),
      );

      // 1. Cancelled/failed payment creates server order first, launches Razorpay
      //    with server order_id, and calls /payment_status with status='failed'.
      final cancelledContainer = ProviderContainer(
        overrides: [
          tokenRepositoryProvider.overrideWithValue(tokenRepo),
          razorpayCheckoutServiceProvider.overrideWithValue(
            _TestRazorpayGateway((
              keyId,
              amountInInr,
              salonName,
              description,
              customerName,
              customerPhone,
              orderId,
            ) async {
              expect(keyId, 'rzp_test_U1bMQcpBf5jTNR');
              expect(amountInInr, 15.0);
              expect(orderId, 'order_U7y5jyTqynVdJd');
              throw const ValidationException(
                'Payment was cancelled.',
                code: 'PAYMENT_CANCELLED',
              );
            }),
          ),
        ],
      );
      addTearDown(cancelledContainer.dispose);

      const paidSalon = Salon(
        profileId: 14,
        sequenceNo: 'QK-00014',
        salonUserId: 'rahul_salon',
        name: 'QKaro Luxury Salon',
        tagline: 'Welcome',
        address: '123 MG Road',
        city: 'Ahmedabad',
        emergencyPhone: '9876543210',
        experienceYearsText: '5',
        performanceLabel: '99%',
        weekdayHours: '09:00 AM - 08:00 PM',
        saturdayHours: '09:00 AM - 08:00 PM',
        sundayHours: '10:00 AM - 06:00 PM',
        advanceAmount: 10.0,
        taxAmount: 2.0,
        platformFee: 3.0,
        totalAmount: 15.0,
        imageUrl: '',
      );

      final cancelledBooking = await cancelledContainer
          .read(customerDetailsViewModelProvider.notifier)
          .submitBooking(
            salon: paidSalon,
            fullName: 'Gopal',
            mobileNumber: '9876543210',
            age: 30,
            note: 'abc , pqr',
          );
      expect(cancelledBooking, isNull);
      expect(bookingCalls, hasLength(1));
      expect(bookingCalls.first['note'], 'abc , pqr');
      expect(bookingCalls.first['services'], isA<Map<String, dynamic>>());
      expect(paymentStatusBodies, hasLength(1));
      expect(paymentStatusBodies.first['method'], 'call');
      final failedParams =
          paymentStatusBodies.first['params'] as Map<String, dynamic>;
      expect(failedParams['queu_id'], 109);
      expect(failedParams['razorpay_order_id'], 'order_U7y5jyTqynVdJd');
      expect(failedParams['status'], 'failed');
      expect(
        cancelledContainer.read(customerDetailsViewModelProvider).errorMessage,
        contains('Payment marked failed on server.'),
      );
      expect(await tokenRepo.getCachedActiveToken(), isNull);

      // 2. Successful payment launches Razorpay with server order_id & sends
      //    order/payment/signature + status='success' to /payment_status.
      final progressMessages = <String?>[];
      final successContainer = ProviderContainer(
        overrides: [
          tokenRepositoryProvider.overrideWithValue(tokenRepo),
          razorpayCheckoutServiceProvider.overrideWithValue(
            _TestRazorpayGateway((
              keyId,
              amountInInr,
              salonName,
              description,
              customerName,
              customerPhone,
              orderId,
            ) async {
              expect(keyId, 'rzp_test_U1bMQcpBf5jTNR');
              expect(amountInInr, 15.0);
              expect(salonName, 'QKaro Luxury Salon');
              expect(customerName, 'Gopal');
              expect(customerPhone, '9876543210');
              expect(orderId, 'order_U7y5jyTqynVdJd');
              return const RazorpayCheckoutResult(
                paymentId: 'pay_U7y5ydYMEquj6O',
                orderId: 'order_U7y5jyTqynVdJd',
                signature: '9f86d081884c7d659a2feaa0c55ad015',
                paymentMethodName: 'Razorpay',
              );
            }),
          ),
        ],
      );
      addTearDown(successContainer.dispose);
      successContainer.listen(
        customerDetailsViewModelProvider.select((s) => s.progressMessage),
        (_, next) => progressMessages.add(next),
      );

      final confirmed = await successContainer
          .read(customerDetailsViewModelProvider.notifier)
          .submitBooking(
            salon: paidSalon,
            fullName: 'Gopal',
            mobileNumber: '9876543210',
            age: 30,
            note: 'abc , pqr',
            selectedServices: const <SalonService>[
              SalonService(
                id: '5',
                name: 'Hair Cut',
                description: 'Cut',
                iconKey: 'fa-scissors',
              ),
            ],
          );
      expect(confirmed, isNotNull);
      expect(confirmed!.paymentReference, 'pay_U7y5ydYMEquj6O');
      expect(confirmed.razorpayOrderId, 'order_U7y5jyTqynVdJd');
      expect(confirmed.paymentStatus, 'paid');
      expect(bookingCalls, hasLength(2));
      expect(bookingCalls[1]['total_amount'], 15.0);
      expect(bookingCalls[1]['note'], 'abc , pqr');
      expect(bookingCalls[1]['services'], <Map<String, dynamic>>[
        <String, dynamic>{'id': 5, 'name': 'Hair Cut'},
      ]);
      expect(paymentStatusBodies, hasLength(2));
      expect(paymentStatusBodies[1]['method'], 'call');
      final successParams =
          paymentStatusBodies[1]['params'] as Map<String, dynamic>;
      expect(successParams, <String, dynamic>{
        'queu_id': 109,
        'razorpay_order_id': 'order_U7y5jyTqynVdJd',
        'razorpay_payment_id': 'pay_U7y5ydYMEquj6O',
        'razorpay_signature': '9f86d081884c7d659a2feaa0c55ad015',
        'status': 'success',
      });
      expect(
        progressMessages,
        containsAllInOrder(<String?>[
          'Connecting to server & creating payment order...',
          null,
          'Updating payment status on server...',
          null,
        ]),
      );
      expect(
        successContainer.read(customerDetailsViewModelProvider).statusMessage,
        'Payment verified successfully.',
      );
      expect(await tokenRepo.getCachedActiveToken(), isNotNull);
    });

    test(
        'Parses live order payload (total`_paid_amount, razorpay_key_id, razorpay_order), handles salon-closed failure, and forwards failed Razorpay IDs',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final paymentStatusCalls = <Map<String, dynamic>>[];
      var returnClosed = true;

      final apiClient = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.bookTokenWithPayment) {
          if (returnClosed) {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'fail',
                  'message': 'Salon is currently closed.',
                },
              ],
            });
          }
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'token_data': <String, dynamic>{
                  'profile_id': 4,
                  'profile_name': 'Test 1',
                  'salon_user_id': 'rahul_salon',
                  'queu_id': 47,
                  'queu_number': '001',
                  'visitor_name': 'gopal',
                  'contact': '333',
                  'age': 30,
                  'gender': 'male',
                  'date': '10:06 PM',
                  'location': '123 MG Road, Ahmedabad',
                  'emergency_contact': '111',
                  'note': 'abc , pqr',
                  'payment_status': 'pending',
                  'total`_paid_amount': 13.0,
                  'razorpay_order_id': 'order_U82P6FI5bNcAPJ',
                  'razorpay_key_id': 'rzp_test_U1bMQcpBf5jTNR',
                  'amount': 13.0,
                  'currency': 'INR',
                  'razorpay_order': <String, dynamic>{
                    'amount': 13.0,
                    'currency': 'INR',
                    'id': 'order_U82P6FI5bNcAPJ',
                    'status': 'created',
                  },
                  'transaction_id': 0,
                  'payment_id': 0,
                },
              },
            ],
          });
        }

        expect(options.path, ApiEndpoints.bookTokenPaymentStatus);
        paymentStatusCalls.add(params);
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'message': 'Payment failed notification recorded.',
              'token_data': <String, dynamic>{
                'queu_id': params['queu_id'],
                'razorpay_order_id': params['razorpay_order_id'],
                'razorpay_payment_id': params['razorpay_payment_id'],
                'payment_status': 'failed',
              },
            },
          ],
        });
      });

      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: LocalStorageService(),
      );

      const salon = Salon(
        profileId: 4,
        sequenceNo: 'QK-00004',
        salonUserId: 'rahul_salon',
        name: 'Fallback Salon Name',
        tagline: 'Welcome',
        address: '123 MG Road, Ahmedabad',
        city: 'Ahmedabad',
        emergencyPhone: '111',
        experienceYearsText: '5',
        performanceLabel: '99%',
        weekdayHours: '09:00 AM - 08:00 PM',
        saturdayHours: '09:00 AM - 08:00 PM',
        sundayHours: '10:00 AM - 06:00 PM',
        advanceAmount: 10.0,
        taxAmount: 1.0,
        platformFee: 2.0,
        totalAmount: 13.0,
        imageUrl: '',
      );

      var razorpayCalled = false;
      final closedContainer = ProviderContainer(
        overrides: [
          tokenRepositoryProvider.overrideWithValue(tokenRepo),
          razorpayCheckoutServiceProvider.overrideWithValue(
            _TestRazorpayGateway((
              keyId,
              amountInInr,
              salonName,
              description,
              customerName,
              customerPhone,
              orderId,
            ) async {
              razorpayCalled = true;
              throw const ValidationException('Should not open when closed');
            }),
          ),
        ],
      );
      addTearDown(closedContainer.dispose);

      // 1. Salon closed response stops before opening Razorpay and exposes server message.
      final closedResult = await closedContainer
          .read(customerDetailsViewModelProvider.notifier)
          .submitBooking(
            salon: salon,
            fullName: 'gopal',
            mobileNumber: '333',
            age: 30,
            note: 'abc , pqr',
          );
      expect(closedResult, isNull);
      expect(razorpayCalled, isFalse);
      expect(
        closedContainer.read(customerDetailsViewModelProvider).errorMessage,
        'Salon is currently closed.',
      );

      // 2. Live order payload opens Razorpay with server key, 13.0 INR, profile_name 'Test 1',
      //    user details, and forwards gateway failure payment_id to /payment_status.
      returnClosed = false;
      final failedContainer = ProviderContainer(
        overrides: [
          tokenRepositoryProvider.overrideWithValue(tokenRepo),
          razorpayCheckoutServiceProvider.overrideWithValue(
            _TestRazorpayGateway((
              keyId,
              amountInInr,
              salonName,
              description,
              customerName,
              customerPhone,
              orderId,
            ) async {
              expect(keyId, 'rzp_test_U1bMQcpBf5jTNR');
              expect(amountInInr, 13.0);
              expect(salonName, 'Test 1');
              expect(description, 'abc , pqr');
              expect(customerName, 'gopal');
              expect(customerPhone, '333');
              expect(orderId, 'order_U82P6FI5bNcAPJ');
              throw const RazorpayPaymentFailedException(
                'Bank declined payment.',
                paymentId: 'pay_failed_meta_77',
                orderId: 'order_U82P6FI5bNcAPJ',
              );
            }),
          ),
        ],
      );
      addTearDown(failedContainer.dispose);

      final failedResult = await failedContainer
          .read(customerDetailsViewModelProvider.notifier)
          .submitBooking(
            salon: salon,
            fullName: 'gopal',
            mobileNumber: '333',
            age: 30,
            note: 'abc , pqr',
          );
      expect(failedResult, isNull);
      expect(paymentStatusCalls, hasLength(1));
      expect(paymentStatusCalls.first, <String, dynamic>{
        'queu_id': 47,
        'razorpay_order_id': 'order_U82P6FI5bNcAPJ',
        'razorpay_payment_id': 'pay_failed_meta_77',
        'razorpay_signature': '',
        'status': 'failed',
      });
      expect(
        failedContainer.read(customerDetailsViewModelProvider).errorMessage,
        contains('Bank declined payment.'),
      );
      expect(
        failedContainer.read(customerDetailsViewModelProvider).errorMessage,
        contains('Payment failed notification recorded.'),
      );
    });

    test(
        'PartnerOpenStatusViewModel calls /api/qkaro/salon/opne/close, auto-follows weekly hours, and persists manual button state',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final calls = <Map<String, dynamic>>[];

      final apiClient = _createClient((options, body) async {
        expect(options.path, ApiEndpoints.partnerSalonOpenClose);
        expect(body['method'], 'call');
        final params = body['params'] as Map<String, dynamic>;
        calls.add(params);
        final isOpen = params['is_open'] as bool;
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'is_open': isOpen,
              'message': isOpen
                  ? 'Salon opened by owner.'
                  : 'Salon closed by owner.',
            },
          ],
        });
      });

      final storage = LocalStorageService();
      final partnerRepo = PartnerRepositoryImpl(
        apiService: PartnerApiService(apiClient: apiClient),
        mockService: MockPartnerDataService(),
        storageService: storage,
      );

      // Scheduled open at 2:00 PM vs closed at 11:00 PM when isOpen is null (auto schedule).
      const baseOwner = PartnerAccount(
        ownerId: 1,
        profileId: 14,
        sequenceNo: 'QK-00014',
        salonName: 'Maruti Salon',
        ownerName: 'Gopal',
        username: 'maruti_salon',
        mobileNumber: '9876543210',
        address: '123 MG Road',
        category: SalonCategoryType.unisex,
        weekdayHours: '10:00 AM - 10:00 PM',
        saturdayHours: '10:00 AM - 10:00 PM',
        sundayHours: '10:00 AM - 10:00 PM',
        authToken: '2f4e3cd3bf114cdb9365df3a1952ce49',
      );

      final weekdayOpenTime = DateTime(2026, 12, 4, 14, 0);
      final lateClosedTime = DateTime(2026, 12, 4, 23, 0);
      expect(baseOwner.openStatusAt(weekdayOpenTime), SalonOpenStatus.open);
      expect(baseOwner.isEffectivelyOpen(weekdayOpenTime), isTrue);
      expect(
        baseOwner.openStatusAt(lateClosedTime),
        SalonOpenStatus.alreadyClosed,
      );
      expect(baseOwner.isEffectivelyOpen(lateClosedTime), isFalse);

      final container = ProviderContainer(
        overrides: [
          partnerRepositoryProvider.overrideWithValue(partnerRepo),
        ],
      );
      addTearDown(container.dispose);
      container.read(activePartnerOwnerProvider.notifier).setOwner(baseOwner);

      // 1. Manually close during running hours (is_open: false).
      final closeRes = await container
          .read(partnerOpenStatusViewModelProvider.notifier)
          .toggleOpenClose(false);
      expect(closeRes, isA<Success<String>>());
      expect((closeRes as Success<String>).data, 'Salon closed by owner.');
      expect(calls, hasLength(1));
      expect(calls[0], <String, dynamic>{
        'token': '2f4e3cd3bf114cdb9365df3a1952ce49',
        'profile_id': 14,
        'is_open': false,
      });

      final closedOwner = container.read(activePartnerOwnerProvider)!;
      expect(
        closedOwner.openStatusAt(weekdayOpenTime),
        SalonOpenStatus.alreadyClosed,
      );
      expect(closedOwner.isEffectivelyOpen(weekdayOpenTime), isFalse);

      // Verify persisted button state survives reload via getCachedOwner().
      final restoredClosed = await partnerRepo.getCachedOwner();
      expect(restoredClosed?.isOpen, isFalse);
      expect(
        restoredClosed?.openStatusAt(weekdayOpenTime),
        SalonOpenStatus.alreadyClosed,
      );

      // 2. Manually re-open even after scheduled hours (is_open: true).
      final openRes = await container
          .read(partnerOpenStatusViewModelProvider.notifier)
          .toggleOpenClose(true);
      expect(openRes, isA<Success<String>>());
      expect((openRes as Success<String>).data, 'Salon opened by owner.');
      expect(calls, hasLength(2));
      expect(calls[1], <String, dynamic>{
        'token': '2f4e3cd3bf114cdb9365df3a1952ce49',
        'profile_id': 14,
        'is_open': true,
      });

      final reopenedOwner = container.read(activePartnerOwnerProvider)!;
      expect(reopenedOwner.openStatusAt(lateClosedTime), SalonOpenStatus.open);
      expect(reopenedOwner.isEffectivelyOpen(lateClosedTime), isTrue);

      final restoredOpen = await partnerRepo.getCachedOwner();
      expect(restoredOpen?.isOpen, isTrue);
      expect(restoredOpen?.manualOpenOverride, isTrue);
    });

    test('ApiClient.formatPayloadForLog pretty-prints JSON and preserves plain text', () {
      final mapFormatted = ApiClient.formatPayloadForLog(<String, dynamic>{
        'jsonrpc': '2.0',
        'params': <String, dynamic>{'profile_id': 14, 'is_open': true},
      });
      expect(mapFormatted, contains('"jsonrpc": "2.0"'));
      expect(mapFormatted, contains('"is_open": true'));

      final strFormatted = ApiClient.formatPayloadForLog(
        '{"result":[{"result":"success","queu_id":47}]}',
      );
      expect(strFormatted, contains('"result": "success"'));
      expect(strFormatted, contains('"queu_id": 47'));

      expect(ApiClient.formatPayloadForLog('OK'), 'OK');
    });

    test('Customer Salon.openStatusAt uses server is_open status instead of hours timeline', () {
      final afterHours = DateTime(2026, 12, 4, 23, 5);
      final openHours = DateTime(2026, 12, 4, 14, 0);

      final forcedOpenSalon = SalonDto.fromJson(<String, dynamic>{
        'profile_id': 11,
        'name': 'Max Salon',
        'weekday_hours': '09:00 AM - 08:00 PM',
        'is_open': true,
      }).toDomain();
      expect(forcedOpenSalon.openStatusAt(afterHours), SalonOpenStatus.open);

      final forcedClosedSalon = SalonDto.fromJson(<String, dynamic>{
        'profile_id': 11,
        'name': 'Max Salon',
        'weekday_hours': '09:00 AM - 08:00 PM',
        'is_open': false,
      }).toDomain();
      expect(
        forcedClosedSalon.openStatusAt(openHours),
        SalonOpenStatus.alreadyClosed,
      );
    });

    test(
        'FCM device_token is sent under device_token on partner login/register and customer book_token APIs',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final capturedDeviceTokens = <String, String?>{};
      final fcmStub = _StubFcmTokenProvider('fcm_live_device_tok_987');

      final apiClient = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        capturedDeviceTokens[options.path] = params['device_token'] as String?;

        if (options.path == ApiEndpoints.partnerLogin) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'token': 'tok_live',
                'profile_id': 14,
                'salon_user_id': 'maruti@gmail.com',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.salonAboutUs) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'unsuccess',
                'message': 'Not found',
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.partnerRegister) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'message': 'Registered',
                'salon_data': <String, dynamic>{
                  'profile_id': 15,
                  'sequence_no': 'QK-00015',
                  'state': 'waiting',
                },
              },
            ],
          });
        }
        return _jsonResponse(<String, dynamic>{
          'result': <dynamic>[
            <String, dynamic>{
              'result': 'success',
              'token_data': <String, dynamic>{
                'profile_id': 14,
                'queu_id': 71,
                'queu_number': '007',
                'visitor_name': 'Ram',
                'contact': '9876543210',
                'gender': 'male',
                'age': 28,
                'payment_status': 'paid',
              },
            },
          ],
        });
      });

      final partnerRepo = PartnerRepositoryImpl(
        apiService: PartnerApiService(apiClient: apiClient),
        mockService: MockPartnerDataService(),
        storageService: LocalStorageService(),
        fcmTokenProvider: fcmStub,
      );
      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: LocalStorageService(),
        fcmTokenProvider: fcmStub,
      );

      await partnerRepo.loginOwner(
        usernameOrMobile: 'maruti@gmail.com',
        password: 'secret',
        keepRegistered: false,
      );
      expect(
        capturedDeviceTokens[ApiEndpoints.partnerLogin],
        'fcm_live_device_tok_987',
      );

      await partnerRepo.registerSalon(request: _sampleRegistration);
      expect(
        capturedDeviceTokens[ApiEndpoints.partnerRegister],
        'fcm_live_device_tok_987',
      );

      const freeSalon = Salon(
        profileId: 14,
        sequenceNo: 'QK-00014',
        salonUserId: 'maruti_salon',
        name: 'Maruti Salon',
        tagline: 'Welcome',
        address: 'MG Road',
        emergencyPhone: '9876543210',
        experienceYearsText: '5',
        performanceLabel: '99%',
        weekdayHours: '09:00 AM - 08:00 PM',
        saturdayHours: '09:00 AM - 08:00 PM',
        sundayHours: '10:00 AM - 06:00 PM',
        advanceAmount: 0,
        taxAmount: 0,
        platformFee: 0,
        totalAmount: 0,
        imageUrl: '',
      );
      await tokenRepo.bookTokenWithPayment(
        salon: freeSalon,
        customer: const CustomerDetails(
          fullName: 'Ram',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
        ),
      );
      expect(
        capturedDeviceTokens[ApiEndpoints.bookTokenWithPayment],
        'fcm_live_device_tok_987',
      );
      expect(
        capturedDeviceTokens.containsKey(ApiEndpoints.bookToken),
        isFalse,
      );

      const paidSalon = Salon(
        profileId: 14,
        sequenceNo: 'QK-00014',
        salonUserId: 'maruti_salon',
        name: 'Maruti Salon',
        tagline: 'Welcome',
        address: 'MG Road',
        emergencyPhone: '9876543210',
        experienceYearsText: '5',
        performanceLabel: '99%',
        weekdayHours: '09:00 AM - 08:00 PM',
        saturdayHours: '09:00 AM - 08:00 PM',
        sundayHours: '10:00 AM - 06:00 PM',
        advanceAmount: 10,
        taxAmount: 2,
        platformFee: 3,
        totalAmount: 15,
        imageUrl: '',
      );
      await tokenRepo.bookTokenWithPayment(
        salon: paidSalon,
        customer: const CustomerDetails(
          fullName: 'Ram',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 28,
        ),
      );
      expect(
        capturedDeviceTokens[ApiEndpoints.bookTokenWithPayment],
        'fcm_live_device_tok_987',
      );
    });

    test(
        'Offline salon/services cache updates in background and switching salons destroys old salon data',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      var serviceFetchCount = 0;

      final apiClient = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.salonAboutUs) {
          final requestedProfile = (params['profile_id'] as num?)?.toInt();
          final seq = (params['sequence_no'] ?? '').toString();
          if (requestedProfile == 22 || seq == 'QK-00022') {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'success',
                  'about_data': <String, dynamic>{
                    'profile_id': 22,
                    'salon_user_id': 'studio22',
                    'name': 'Studio 22 Salon',
                    'reference no': 'QK-00022',
                    'open_close_status': 'close',
                    'weekday_hours': '09:00 AM - 08:00 PM',
                  },
                },
              ],
            });
          }
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'about_data': <String, dynamic>{
                  'profile_id': 11,
                  'salon_user_id': 'max_salon',
                  'name': 'Max Salon',
                  'reference no': 'QK-00011',
                  'weekday_hours': '09:00 AM - 08:00 PM',
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.salonServices) {
          serviceFetchCount++;
          final requestedProfile = (params['profile_id'] as num?)?.toInt();
          if (requestedProfile == 22) {
            return _jsonResponse(<String, dynamic>{
              'result': <dynamic>[
                <String, dynamic>{
                  'result': 'success',
                  'service_data': <dynamic>[
                    <String, dynamic>{
                      'id': 90,
                      'name': 'Beard Spa',
                      'price': 300.0,
                      'approx_time': 25,
                    },
                  ],
                },
              ],
            });
          }
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'service_data': <dynamic>[
                  <String, dynamic>{
                    'id': 10,
                    'name': serviceFetchCount == 1 ? 'Haircut' : 'Haircut Pro',
                    'price': 200.0,
                    'approx_time': 20,
                  },
                ],
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final storage = LocalStorageService();
      final salonRepo = SalonRepositoryImpl(
        apiService: SalonApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: storage,
      );

      // 1. Fetch Salon 11 & services -> persisted offline; omitted is_open stays Open even late night.
      final firstRes = await salonRepo.fetchSalonAbout(sequenceNo: 'QK-00011');
      final firstSalon = (firstRes as Success<Salon>).data;
      expect(firstSalon.openStatusAt(DateTime(2026, 12, 7, 23, 30)), SalonOpenStatus.open);

      await salonRepo.getSalonServices(
        profileId: 11,
        salonUserId: 'max_salon',
        sequenceNo: 'QK-00011',
      );
      await storage.saveActiveTokenJson(<String, dynamic>{
        'profile_id': 11,
        'queu_id': 501,
        'queu_number': '011',
      });

      final cachedServices = await salonRepo.getCachedSalonServices(
        profileId: 11,
        salonUserId: 'max_salon',
        sequenceNo: 'QK-00011',
      );
      expect(cachedServices.map((s) => s.name), <String>['Haircut']);

      // Background forceRefresh updates stored offline services.
      final refreshedServices = await salonRepo.getSalonServices(
        profileId: 11,
        salonUserId: 'max_salon',
        sequenceNo: 'QK-00011',
        forceRefresh: true,
      );
      expect(
        (refreshedServices as Success<List<SalonService>>).data.map((s) => s.name),
        <String>['Haircut Pro'],
      );
      expect(
        (await salonRepo.getCachedSalonServices(profileId: 11))
            .map((s) => s.name),
        <String>['Haircut Pro'],
      );

      // 2. Switching to Salon 22 destroys old Salon 11 services & active token and keeps Salon 22.
      final secondRes = await salonRepo.fetchSalonAbout(sequenceNo: 'QK-00022');
      final secondSalon = (secondRes as Success<Salon>).data;
      expect(secondSalon.profileId, 22);
      expect(
        secondSalon.openStatusAt(DateTime(2026, 12, 7, 13, 0)),
        SalonOpenStatus.alreadyClosed,
      );
      expect(await storage.readActiveTokenJson(), isNull);
      expect(await salonRepo.getCachedSalonServices(profileId: 11), isEmpty);

      await salonRepo.getSalonServices(profileId: 22, sequenceNo: 'QK-00022');
      expect(
        (await salonRepo.getCachedSalonServices(profileId: 22)).map((s) => s.name),
        <String>['Beard Spa'],
      );
      expect((await salonRepo.getCachedSalon())?.profileId, 22);
    });

    test(
        'Booking APIs calculate total_duration from selected services or fall back to minimum_duration, and token Running labels replace In Chair',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final capturedDurations = <int?>[];

      final apiClient = _createClient((options, body) async {
        final params = body['params'] as Map<String, dynamic>;
        if (options.path == ApiEndpoints.salonAboutUs) {
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'about_data': <String, dynamic>{
                  'profile_id': 31,
                  'salon_user_id': 'aura_salon',
                  'name': 'Aura Salon',
                  'reference no': 'QK-00031',
                  'advance_amount': 10.0,
                  'tax_amount': 1.0,
                  'Platform_fee': 2.0,
                  'total_amount': 13.0,
                  'minimum_duration': 20,
                  'is_open': true,
                },
              },
            ],
          });
        }
        if (options.path == ApiEndpoints.bookTokenWithPayment ||
            options.path == ApiEndpoints.bookToken) {
          capturedDurations.add((params['total_duration'] as num?)?.toInt());
          return _jsonResponse(<String, dynamic>{
            'result': <dynamic>[
              <String, dynamic>{
                'result': 'success',
                'token_data': <String, dynamic>{
                  'profile_id': 31,
                  'queu_id': 88,
                  'queu_number': '009',
                  'visitor_name': params['name'],
                  'contact': params['phone'],
                  'gender': params['gender'],
                  'age': params['age'],
                  'expected_duration': '05:55 PM (45 mins)',
                  'payment_status': 'pending',
                },
              },
            ],
          });
        }
        fail('Unexpected path: ${options.path}');
      });

      final storage = LocalStorageService();
      final salonRepo = SalonRepositoryImpl(
        apiService: SalonApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: storage,
      );
      final tokenRepo = TokenRepositoryImpl(
        apiService: TokenApiService(apiClient: apiClient),
        mockService: MockSalonDataService(),
        storageService: storage,
      );
      final partnerApi = PartnerApiService(apiClient: apiClient);

      final aboutRes = await salonRepo.fetchSalonAbout(sequenceNo: 'QK-00031');
      final salon = (aboutRes as Success<Salon>).data;
      expect(salon.minimumDuration, 20);

      // 1. Customer booking WITH selected services -> sums durationMinutes (30 + 15 = 45).
      final withServicesRes = await tokenRepo.bookTokenWithPayment(
        salon: salon,
        customer: const CustomerDetails(
          fullName: 'Gopal',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 29,
        ),
        selectedServices: const <SalonService>[
          SalonService(
            id: '1',
            name: 'Haircut',
            description: 'Cut',
            iconKey: 'fa-scissors',
            durationMinutes: 30,
          ),
          SalonService(
            id: '2',
            name: 'Beard',
            description: 'Trim',
            iconKey: 'fa-scissors',
            durationMinutes: 15,
          ),
        ],
      );
      expect(
        (withServicesRes as Success<TokenBooking>).data.expectedDuration,
        '05:55 PM (45 mins)',
      );
      final numericDto = TokenBookingDto.fromJson(<String, dynamic>{
        'queu_id': 90,
        'queu_number': '010',
        'expected_duration': 35,
      });
      expect(numericDto.toDomain().expectedDuration, '35 mins');

      // 2. Customer booking WITHOUT services -> falls back to minimum_duration (20).
      await tokenRepo.bookTokenWithPayment(
        salon: salon,
        customer: const CustomerDetails(
          fullName: 'Gopal',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 29,
        ),
      );

      // 3. Owner booking WITHOUT services -> falls back to minimum_duration (20).
      await partnerApi.createOwnerToken(
        profileId: 31,
        salonUserId: 'aura_salon',
        customer: const CustomerDetails(
          fullName: 'Walkin',
          mobileNumber: '9876543210',
          gender: Gender.male,
          age: 25,
        ),
        minimumDuration: salon.minimumDuration,
      );

      expect(capturedDurations, <int?>[45, 20, 20]);

      // 4. Verify Running labels replace In Chair across token status models/formatters.
      expect(QueueEntryStage.inChair.label, 'Running');
      expect(TokenState.inChair.label, 'Running');
      expect(Formatters.ordinalInLine(0), 'RUNNING');

      // 5. LiveQueueMapper sums approx_time of active tokens ahead to estimate recent token wait.
      final queueStatus = LiveQueueMapper.fromDtoList(
        salon: salon,
        activeBooking: TokenBookingDto.fromJson(<String, dynamic>{
          'profile_id': 31,
          'queu_id': 303,
          'queu_number': '003',
          'visitor_name': 'Gopal',
          'contact': '9876543210',
        }).toDomain(),
        rawEntries: <QueueEntryDto>[
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 300,
            'queu_number': '000',
            'name': 'Visited Guest',
            'gender': 'male',
            'status': 'visited',
            'approx_time': 25,
          }),
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 301,
            'queu_number': '001',
            'name': 'Running Guest',
            'gender': 'male',
            'status': 'running',
            'approx_time': 25,
          }),
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 302,
            'queu_number': '002',
            'name': 'Waiting Guest',
            'gender': 'female',
            'status': 'waiting',
            'approx_time': 15,
          }),
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 303,
            'queu_number': '003',
            'name': 'Gopal',
            'gender': 'male',
            'status': 'waiting',
            'approx_time': 20,
          }),
        ],
      );
      expect(queueStatus.hasActiveUserToken, isTrue);
      expect(queueStatus.peopleAheadCount, 2);
      expect(queueStatus.queuePosition, 3);
      // 25 (running) + 15 (waiting) = 40 mins wait before token #003 (visited excluded).
      expect(queueStatus.estimatedTurnMinutes, 40);
      expect(queueStatus.userTokenApproxMinutes, 20);
      expect(queueStatus.entries[1].estimatedMinutes, 0);
      expect(queueStatus.entries[2].estimatedMinutes, 25);
      expect(queueStatus.entries[3].estimatedMinutes, 40);
      expect(queueStatus.alertSubtitle, contains('Est. wait ~40 mins'));

      // 6. Payment update preserves booked queu_id/queu_number even when server returns false/null,
      // and persists them into LocalStorageService for restart/live-status matching.
      await storage.saveBookedTokenIdentity(
        queuId: 88,
        tokenNumber: '009',
        profileId: 31,
      );
      expect(await storage.readSavedQueId(), 88);
      expect(await storage.readSavedTokenNumber(), '009');
      expect((await tokenRepo.getCachedActiveToken())?.queuNumber, '009');

      final odooFalseSafeDto = TokenBookingDto.fromJson(<String, dynamic>{
        'profile_id': 31,
        'que_id': '104',
        'token_number': '012',
        'visitor_name': false,
        'contact': false,
        'age': false,
        'expected_duration': false,
      });
      expect(odooFalseSafeDto.queuId, 104);
      expect(odooFalseSafeDto.queuNumber, '012');
    });
  });
}

class _StubFcmTokenProvider implements FcmTokenProvider {
  _StubFcmTokenProvider(this._token);

  final String _token;

  @override
  Future<String> getDeviceToken() async => _token;
}

class _TestRazorpayGateway implements RazorpayCheckoutGateway {
  _TestRazorpayGateway(this._handler);

  final Future<RazorpayCheckoutResult> Function(
    String keyId,
    double amountInInr,
    String salonName,
    String description,
    String customerName,
    String customerPhone,
    String? orderId,
  ) _handler;

  @override
  Future<RazorpayCheckoutResult> openCheckout({
    required String keyId,
    required double amountInInr,
    required String salonName,
    required String description,
    required String customerName,
    required String customerPhone,
    String? orderId,
  }) {
    return _handler(
      keyId,
      amountInInr,
      salonName,
      description,
      customerName,
      customerPhone,
      orderId,
    );
  }
}

extension on SalonService {
  SalonService copyWithForTest() => SalonService(
        id: id,
        name: 'Premium Haircut',
        description: 'Updated description',
        iconKey: iconKey,
        priceInr: 450.0,
        durationMinutes: 40,
        sequence: sequence,
        isActive: true,
      );
}
