import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import 'common.dart';

/// Medical disclaimer card shown on Home, Onboarding and Profile
/// (required by the App Store and Google Play for health apps).
class MedicalDisclaimer extends StatelessWidget {
  const MedicalDisclaimer({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F5F2),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.grey),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.medical_information_outlined,
            color: AppColors.green, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appText('Medical disclaimer', 'إخلاء مسؤولية طبي'),
                style: const TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                appText(
                  'This app is for tracking and educational purposes only. It does not diagnose or treat any condition and does not replace professional medical advice. Always follow your doctor\'s instructions, and never delay seeking care because of something in this app. In an emergency, call your local emergency number or go to the nearest emergency room immediately.',
                  'هذا التطبيق مخصص للمتابعة والأغراض التعليمية فقط. لا يقدّم تشخيصاً أو علاجاً لأي حالة ولا يحلّ محل المشورة الطبية المتخصصة. اتبع دائماً تعليمات طبيبك، ولا تؤخر طلب الرعاية الطبية بسبب أي معلومة في التطبيق. في حالات الطوارئ، اتصل برقم الطوارئ أو توجّه إلى أقرب قسم طوارئ فوراً.',
                ),
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                  height: 1.55,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}