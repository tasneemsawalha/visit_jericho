import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignUpFormState {
  final int currentStep;
  final String email;
  final String password;
  final String confirmPassword;
  final String fullName;
  final String phone;
  final String country;
  final String city;
  final String destinationSlug;
  final String dateOfBirth;
  final String role;
  final List<String> interestSlugs;
  final String shopName;
  final String shopType;
  final String shopDescription;
  final bool vendorCommissionAccepted;
  final String guideLanguages;
  final String guideExperience;
  final String guideBio;

  SignUpFormState({
    this.currentStep = 0,
    this.email = '',
    this.password = '',
    this.confirmPassword = '',
    this.fullName = '',
    this.phone = '',
    this.country = '',
    this.city = '',
    this.destinationSlug = '',
    this.dateOfBirth = '',
    this.role = 'visitor',
    this.interestSlugs = const [],
    this.shopName = '',
    this.shopType = 'other',
    this.shopDescription = '',
    this.vendorCommissionAccepted = false,
    this.guideLanguages = '',
    this.guideExperience = '',
    this.guideBio = '',
  });

  SignUpFormState copyWith({
    int? currentStep,
    String? email,
    String? password,
    String? confirmPassword,
    String? fullName,
    String? phone,
    String? country,
    String? city,
    String? destinationSlug,
    String? dateOfBirth,
    String? role,
    List<String>? interestSlugs,
    String? shopName,
    String? shopType,
    String? shopDescription,
    bool? vendorCommissionAccepted,
    String? guideLanguages,
    String? guideExperience,
    String? guideBio,
  }) {
    return SignUpFormState(
      currentStep: currentStep ?? this.currentStep,
      email: email ?? this.email,
      password: password ?? this.password,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      country: country ?? this.country,
      city: city ?? this.city,
      destinationSlug: destinationSlug ?? this.destinationSlug,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      role: role ?? this.role,
      interestSlugs: interestSlugs ?? this.interestSlugs,
      shopName: shopName ?? this.shopName,
      shopType: shopType ?? this.shopType,
      shopDescription: shopDescription ?? this.shopDescription,
      vendorCommissionAccepted:
    vendorCommissionAccepted ??
    this.vendorCommissionAccepted,
      guideLanguages: guideLanguages ?? this.guideLanguages,
      guideExperience: guideExperience ?? this.guideExperience,
      guideBio: guideBio ?? this.guideBio,
    );
  }
}

final signUpFormProvider =
    StateNotifierProvider<SignUpFormNotifier, SignUpFormState>((ref) {
  return SignUpFormNotifier();
});

class SignUpFormNotifier extends StateNotifier<SignUpFormState> {
  SignUpFormNotifier() : super(SignUpFormState());

  void setEmail(String email) => state = state.copyWith(email: email);
  void setPassword(String password) =>
      state = state.copyWith(password: password);
  void setConfirmPassword(String confirmPassword) =>
      state = state.copyWith(confirmPassword: confirmPassword);
  void setFullName(String fullName) =>
      state = state.copyWith(fullName: fullName);
  void setPhone(String phone) => state = state.copyWith(phone: phone);
  void setCountry(String country) => state = state.copyWith(country: country);
  void setCity(String city) => state = state.copyWith(city: city);
  void setDestination(String slug, String city) =>
      state = state.copyWith(destinationSlug: slug, city: city);
  void setDateOfBirth(String dob) => state = state.copyWith(dateOfBirth: dob);
  void setRole(String role) {
  state = state.copyWith(
    role: role,
    vendorCommissionAccepted:
        role == 'vendor'
            ? state.vendorCommissionAccepted
            : false,
  );
}
  void setShopName(String value) => state = state.copyWith(shopName: value);
  void setShopType(String value) => state = state.copyWith(shopType: value);
  void setShopDescription(String value) =>
      state = state.copyWith(shopDescription: value);

      void setVendorCommissionAccepted(
  bool value,
) {
  state = state.copyWith(
    vendorCommissionAccepted: value,
  );
}
  void setGuideLanguages(String value) =>
      state = state.copyWith(guideLanguages: value);
  void setGuideExperience(String value) =>
      state = state.copyWith(guideExperience: value);
  void setGuideBio(String value) =>
      state = state.copyWith(guideBio: value);

  void toggleInterest(String slug) {
    final next = List<String>.from(state.interestSlugs);
    if (next.contains(slug)) {
      next.remove(slug);
    } else {
      next.add(slug);
    }
    state = state.copyWith(interestSlugs: next);
  }

  void nextStep() => state = state.copyWith(currentStep: state.currentStep + 1);
  void previousStep() =>
      state = state.copyWith(currentStep: state.currentStep - 1);
  void reset() => state = SignUpFormState();
}
