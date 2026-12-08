import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../domain/models/customer_details.dart';
import '../../../../domain/models/salon.dart';
import '../../../../domain/models/salon_service.dart';
import '../../../../domain/models/token_booking.dart';
import '../../live_token_status/view_models/live_token_status_view_model.dart';

/// Immutable UI state for the Customer Details input and token booking step.
class CustomerDetailsState extends Equatable {
  /// Creates a [CustomerDetailsState].
  const CustomerDetailsState({
    this.selectedGender = Gender.male,
    this.isSubmitting = false,
    this.progressMessage,
    this.statusMessage,
    this.errorMessage,
  });

  /// Currently chosen gender pill for stylist allocation.
  final Gender selectedGender;

  /// Whether a booking or payment API call is currently running.
  final bool isSubmitting;

  /// Active progress dialog message displayed during server API steps.
  final String? progressMessage;

  /// Server confirmation status message returned after payment update.
  final String? statusMessage;

  /// Submission or payment error message, if any.
  final String? errorMessage;

  /// Returns an updated copy of [CustomerDetailsState].
  CustomerDetailsState copyWith({
    Gender? selectedGender,
    bool? isSubmitting,
    String? progressMessage,
    bool clearProgress = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CustomerDetailsState(
      selectedGender: selectedGender ?? this.selectedGender,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      progressMessage:
          clearProgress ? null : (progressMessage ?? this.progressMessage),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        selectedGender,
        isSubmitting,
        progressMessage,
        statusMessage,
        errorMessage,
      ];
}

/// ViewModel managing customer input state and `/book_token/with/payment` submission.
class CustomerDetailsViewModel extends Notifier<CustomerDetailsState> {
  @override
  CustomerDetailsState build() => const CustomerDetailsState();

  /// Updates the chosen [gender] for stylist allocation.
  void selectGender(Gender gender) {
    state = state.copyWith(selectedGender: gender, clearError: true);
  }

  /// Executes the customer walk-in booking flow via
  /// `/api/qkaro/salon/book_token/with/payment`:
  ///
  /// 1. Calls `/api/qkaro/salon/book_token/with/payment` to create the queue
  ///    token (`queu_id`) and, when payment is required, the Razorpay server
  ///    order (`order_id`).
  /// 2. If the server returns a `razorpay_order_id`, opens Razorpay Checkout
  ///    using the server's `razorpay_key_id` (or [AppConfig.razorpayKeyId]) and
  ///    `order_id`, then calls `/api/qkaro/salon/book_token/payment_status` to
  ///    finalize or mark failed on the server.
  /// 3. If a zero-fee salon confirms directly without issuing an `order_id`,
  ///    completes immediately without launching Razorpay.
  Future<TokenBooking?> submitBooking({
    required Salon salon,
    required String fullName,
    required String mobileNumber,
    required int age,
    String note = '',
    List<SalonService> selectedServices = const <SalonService>[],
  }) async {
    if (state.isSubmitting) return null;

    final customer = CustomerDetails(
      fullName: fullName.trim(),
      mobileNumber: mobileNumber.replaceAll(RegExp(r'\s+'), ''),
      gender: state.selectedGender,
      age: age,
      note: note.trim(),
    );

    final repository = ref.read(tokenRepositoryProvider);

    if (AppConfig.useMockData) {
      state = state.copyWith(
        isSubmitting: true,
        progressMessage: 'Connecting to server & booking token...',
        clearError: true,
        clearStatusMessage: true,
      );

      final result = await repository.bookTokenWithPayment(
        salon: salon,
        customer: customer,
        selectedServices: selectedServices,
        razorpayPaymentId: AppConfig.dummyRazorpayPaymentId,
        paymentMethodName: AppConfig.defaultPaymentMethodName,
      );

      return result.when(
        onSuccess: (booking) {
          ref.read(activeTokenBookingProvider.notifier).setBooking(booking);
          ref.read(liveTokenStatusViewModelProvider.notifier).reset();
          state = state.copyWith(
            isSubmitting: false,
            clearProgress: true,
          );
          return booking;
        },
        onFailure: (error) {
          state = state.copyWith(
            isSubmitting: false,
            clearProgress: true,
            errorMessage: error.message,
          );
          return null;
        },
      );
    }

    // Step 1: Create customer booking (+ Razorpay order_id when payable).
    state = state.copyWith(
      isSubmitting: true,
      progressMessage: salon.totalAmount > 0
          ? 'Connecting to server & creating payment order...'
          : 'Connecting to server & booking token...',
      clearError: true,
      clearStatusMessage: true,
    );

    final orderResult = await repository.bookTokenWithPayment(
      salon: salon,
      customer: customer,
      selectedServices: selectedServices,
      razorpayPaymentId: AppConfig.dummyRazorpayPaymentId,
      paymentMethodName: AppConfig.defaultPaymentMethodName,
    );

    final pendingBooking = orderResult.when(
      onSuccess: (booking) => booking,
      onFailure: (error) {
        state = state.copyWith(
          isSubmitting: false,
          clearProgress: true,
          errorMessage: error.message,
        );
        return null;
      },
    );
    if (pendingBooking == null) {
      return null;
    }

    // Dismiss server-order progress dialog before opening Razorpay Checkout or completing.
    state = state.copyWith(clearProgress: true);

    final serverOrderId = pendingBooking.razorpayOrderId.trim();
    if (serverOrderId.isEmpty &&
        pendingBooking.queuId > 0 &&
        (salon.totalAmount <= 0 ||
            pendingBooking.paymentStatus.toLowerCase().trim() != 'pending')) {
      ref.read(activeTokenBookingProvider.notifier).setBooking(pendingBooking);
      ref.read(liveTokenStatusViewModelProvider.notifier).reset();
      state = state.copyWith(
        isSubmitting: false,
        clearProgress: true,
      );
      return pendingBooking;
    }

    if (serverOrderId.isEmpty || pendingBooking.queuId <= 0) {
      state = state.copyWith(
        isSubmitting: false,
        clearProgress: true,
        errorMessage:
            'Unable to create payment order for this salon. Please try again.',
      );
      return null;
    }

    // Step 2: Launch Razorpay Checkout with the server-generated order_id & user details.
    var paymentSucceeded = false;
    var resolvedOrderId = serverOrderId;
    var resolvedPaymentId = '';
    var resolvedSignature = '';
    String? paymentFailureMessage;

    final checkoutKey = pendingBooking.razorpayKeyId.trim().isNotEmpty
        ? pendingBooking.razorpayKeyId.trim()
        : AppConfig.razorpayKeyId;
    final checkoutAmount = pendingBooking.totalPaidAmount > 0
        ? pendingBooking.totalPaidAmount
        : salon.totalAmount;
    final checkoutSalonName = pendingBooking.profileName.trim().isNotEmpty &&
            pendingBooking.profileName.trim() != 'Walk-in Desk'
        ? pendingBooking.profileName.trim()
        : salon.name;
    final checkoutDescription = pendingBooking.customer.note.trim().isNotEmpty
        ? pendingBooking.customer.note.trim()
        : (customer.note.isNotEmpty ? customer.note : 'Walk-in Token Booking');
    final checkoutName = pendingBooking.customer.fullName.trim().isNotEmpty
        ? pendingBooking.customer.fullName.trim()
        : customer.fullName;
    final checkoutPhone = pendingBooking.customer.mobileNumber.trim().isNotEmpty
        ? pendingBooking.customer.mobileNumber.trim()
        : customer.mobileNumber;

    try {
      final checkoutResult =
          await ref.read(razorpayCheckoutServiceProvider).openCheckout(
                keyId: checkoutKey,
                amountInInr: checkoutAmount,
                salonName: checkoutSalonName,
                description: checkoutDescription,
                customerName: checkoutName,
                customerPhone: checkoutPhone,
                orderId: resolvedOrderId,
              );
      paymentSucceeded = true;
      resolvedPaymentId = checkoutResult.paymentId.trim();
      final returnedOrder = (checkoutResult.orderId ?? '').trim();
      if (returnedOrder.isNotEmpty) {
        resolvedOrderId = returnedOrder;
      }
      resolvedSignature = (checkoutResult.signature ?? '').trim();
    } on RazorpayPaymentFailedException catch (error) {
      paymentFailureMessage = error.message;
      resolvedPaymentId = (error.paymentId ?? '').trim();
      final failedOrderId = (error.orderId ?? '').trim();
      if (failedOrderId.isNotEmpty) {
        resolvedOrderId = failedOrderId;
      }
      resolvedSignature = (error.signature ?? '').trim();
    } on AppException catch (error) {
      paymentFailureMessage = error.message;
    } catch (_) {
      paymentFailureMessage =
          'Payment could not be completed. Please try again.';
    }

    // Step 3: Notify backend of payment outcome (success or failed).
    state = state.copyWith(
      progressMessage: paymentSucceeded
          ? 'Updating payment status on server...'
          : 'Recording payment status on server...',
    );

    final statusResult = await repository.updatePaymentStatus(
      booking: pendingBooking,
      razorpayOrderId: resolvedOrderId,
      razorpayPaymentId: resolvedPaymentId,
      razorpaySignature: resolvedSignature,
      status: paymentSucceeded ? 'success' : 'failed',
    );

    return statusResult.when(
      onSuccess: (updated) {
        final serverPaymentStatus =
            updated.booking.paymentStatus.toLowerCase().trim();
        final serverConfirmedSuccess = paymentSucceeded &&
            serverPaymentStatus != 'failed' &&
            serverPaymentStatus != 'fail' &&
            serverPaymentStatus != 'cancelled';
        if (serverConfirmedSuccess) {
          ref
              .read(activeTokenBookingProvider.notifier)
              .setBooking(updated.booking);
          ref.read(liveTokenStatusViewModelProvider.notifier).reset();
          state = state.copyWith(
            isSubmitting: false,
            clearProgress: true,
            statusMessage: updated.message,
          );
          return updated.booking;
        }

        final serverMsg = updated.message.trim();
        final reason = (paymentFailureMessage ?? '').trim();
        final displayMessage = switch ((reason.isNotEmpty, serverMsg.isNotEmpty)) {
          (true, true)
              when !serverMsg.toLowerCase().contains(reason.toLowerCase()) &&
                  serverMsg != 'Payment status updated.' =>
            '$reason\n\n$serverMsg',
          (false, true) => serverMsg,
          (true, _) => reason,
          _ => 'Payment failed. Please try again.',
        };

        state = state.copyWith(
          isSubmitting: false,
          clearProgress: true,
          statusMessage: serverMsg,
          errorMessage: displayMessage,
        );
        return null;
      },
      onFailure: (error) {
        final reason = (paymentFailureMessage ?? '').trim();
        final displayMessage = reason.isNotEmpty
            ? '$reason (${error.message})'
            : error.message;
        state = state.copyWith(
          isSubmitting: false,
          clearProgress: true,
          errorMessage: displayMessage,
        );
        return null;
      },
    );
  }
}

/// Riverpod provider exposing [CustomerDetailsViewModel].
final customerDetailsViewModelProvider =
    NotifierProvider<CustomerDetailsViewModel, CustomerDetailsState>(
  CustomerDetailsViewModel.new,
);
