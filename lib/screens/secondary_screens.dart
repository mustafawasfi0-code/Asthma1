import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SignOutScope;
import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/localized_values.dart';
import '../models/profile.dart';
import '../repositories/health_repository.dart';
import '../repositories/profile_repository.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import '../widgets/medical_disclaimer.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final repository = ProfileRepository();
  final doctorName = TextEditingController();
  final doctorPhone = TextEditingController();
  Profile? profile;
  bool loading = true, saving = false, deleting = false;
  String? error;
  String originalDoctorName = '';
  String lastPresentedDoctorName = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    doctorName.dispose();
    doctorPhone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final value = await repository.getCurrent();
      if (value != null) {
        originalDoctorName = value.doctorName ?? '';
        lastPresentedDoctorName = localizedPersonName(originalDoctorName);
        doctorName.text = lastPresentedDoctorName;
        doctorPhone.text = value.doctorPhone ?? '';
      }
      if (mounted) setState(() => profile = value);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = appText(
            'Could not load your profile.',
            'تعذر تحميل ملفك الشخصي.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (doctorName.text == lastPresentedDoctorName) {
      lastPresentedDoctorName = localizedPersonName(originalDoctorName);
      doctorName.text = lastPresentedDoctorName;
    }
  }

  int? get predictedPef {
    final p = profile;
    if (p == null) return null;
    final value = p.sex == 'Female'
        ? p.heightCm * 3.72 + p.age * 2.24 - 232
        : p.heightCm * 5.48 - p.age * 1.93 - 367;
    return value.clamp(1, 1000).round();
  }

  String shown(Object? value) =>
      value == null || value.toString().trim().isEmpty
      ? appText('Not set', 'غير محدد')
      : value.toString();

  Future<void> _save(BuildContext context) async {
    final current = profile;
    if (current == null || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final updated = Profile(
        id: current.id,
        name: current.name,
        city: current.city,
        age: current.age,
        sex: current.sex,
        heightCm: current.heightCm,
        personalBest: current.personalBest, // no longer edited in the app
        // Without this, saving the profile would silently wipe out any
        // triggers the patient has confirmed, since Profile() now defaults
        // triggers to [].
        triggers: current.triggers,
        doctorName: doctorName.text.trim().isEmpty
            ? null
            : doctorName.text.trim() == lastPresentedDoctorName
            ? originalDoctorName
            : doctorName.text.trim(),
        doctorPhone: doctorPhone.text.trim().isEmpty
            ? null
            : doctorPhone.text.trim(),
      );
      await repository.save(updated);
      if (!context.mounted) return;
      setState(() => profile = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(appText('Profile updated', 'تم تحديث الملف الشخصي')),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error = appText(
            'Could not save your profile.',
            'تعذر حفظ الملف الشخصي.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext c) => PageFrame(
    title: appText('Profile', 'الملف الشخصي'),
    subtitle: appText(
      'Manage your health information',
      'إدارة معلوماتك الصحية',
    ),
    child: loading
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(50),
              child: CircularProgressIndicator(),
            ),
          )
        : Column(
            children: [
              const CircleAvatar(
                radius: 48,
                backgroundColor: Color(0xFFE6F4F0),
                child: Icon(Icons.person, size: 52, color: AppColors.blue),
              ),
              const SizedBox(height: 10),
              Text(
                profile?.name == null
                    ? appText('Set your name', 'أدخل اسمك')
                    : localizedPersonName(profile!.name),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              Text(
                profile == null
                    ? appText('Not set', 'غير محدد')
                    : '${localizedCity(profile!.city)} • ${profile!.age} ${appText('years', 'سنة')}',
              ),
              const SizedBox(height: 18),
              AppCard(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.analytics_outlined,
                        color: Colors.blue,
                      ),
                      title: Text(
                        appText('Predicted PEF', 'ذروة التدفق المتوقعة'),
                      ),
                      trailing: Text(shown(predictedPef)),
                    ),
                  ],
                ),
              ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appText('Healthcare Provider', 'مقدم الرعاية الصحية'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: doctorName,
                      decoration: InputDecoration(
                        labelText: appText("Doctor's Name", 'اسم الطبيب'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: doctorPhone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: appText("Doctor's Phone", 'هاتف الطبيب'),
                      ),
                    ),
                  ],
                ),
              ),
              AppCard(
                onTap: () => c.push('/profile/emergency-contact'),
                child: ListTile(
                  leading: const Icon(
                    Icons.emergency_outlined,
                    color: Colors.red,
                  ),
                  title: Text(
                    appText('Emergency Contact', 'جهة اتصال الطوارئ'),
                  ),
                  subtitle: Text(
                    appText(
                      'Add or edit your emergency contact',
                      'إضافة أو تعديل جهة اتصال الطوارئ',
                    ),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              PrimaryButton(
                text: saving
                    ? appText('Saving...', 'جارٍ الحفظ...')
                    : appText('Save Profile', 'حفظ الملف الشخصي'),
                onPressed: saving ? null : () => _save(c),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => c.push('/report'),
                icon: const Icon(Icons.description_outlined),
                label: Text(appText('Doctor Report', 'تقرير الطبيب')),
              ),
              const SizedBox(height: 20),
              const MedicalDisclaimer(),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                key: const ValueKey('profile_logout_button'),
                onPressed: () => _confirmLogout(c),
                icon: const Icon(Icons.logout, color: Colors.red),
                label: Text(
                  appText('Logout', 'تسجيل الخروج'),
                  style: const TextStyle(color: Colors.red),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                key: const ValueKey('profile_delete_account_button'),
                onPressed: deleting ? null : () => _confirmDeleteAccount(c),
                icon: deleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_forever_outlined,
                        color: Colors.red),
                label: Text(
                  deleting
                      ? appText('Deleting...', 'جارٍ الحذف...')
                      : appText('Delete Account', 'حذف الحساب'),
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
  );

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final a = AppState.instance.arabic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(a ? 'حذف الحساب' : 'Delete account'),
        content: Text(
          a
              ? 'سيتم حذف حسابك وجميع بياناتك نهائياً، وتشمل الملف الشخصي وقراءات ذروة التدفق والأعراض والمحفزات والأدوية والتذكيرات وجهة اتصال الطوارئ. لا يمكن التراجع عن هذا الإجراء.'
              : 'Your account and all of your data will be permanently deleted, including your profile, peak flow readings, symptoms, triggers, medications, reminders and emergency contact. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(a ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: Text(a ? 'حذف نهائياً' : 'Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => deleting = true);
    try {
      await repository.deleteAccount();
      // Stop medication reminders and clear the local session.
      try {
        await NotificationService.syncReminders(const []);
      } catch (_) {}
      try {
        await AppState.instance.signOut();
      } catch (_) {
        // The account no longer exists on the server; drop the local session.
        try {
          await SupabaseService.client?.auth.signOut(
            scope: SignOutScope.local,
          );
        } catch (_) {}
      }
      router.go('/auth');
    } catch (_) {
      if (!mounted) return;
      setState(() => deleting = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            appText(
              'Could not delete your account. Check your connection and try again.',
              'تعذر حذف حسابك. تحقق من الاتصال وحاول مجدداً.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final a = AppState.instance.arabic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(a ? 'تسجيل الخروج' : 'Log out'),
        content: Text(
          a
              ? 'هل تريد تسجيل الخروج من حسابك؟'
              : 'Are you sure you want to log out?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(a ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: Text(a ? 'تسجيل الخروج' : 'Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppState.instance.signOut();
    if (context.mounted) context.go('/auth');
  }
}

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});
  @override
  Widget build(BuildContext c) => PageFrame(
    title: appText('Doctor Report', 'تقرير الطبيب'),
    subtitle: '',
    showNav: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: ListTile(
            title: Text(
              appText('Patient Name', 'اسم المريض'),
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            subtitle: Text(appText('Age: — | sex: —', 'العمر: — | الجنس: —')),
            trailing: Icon(Icons.print, color: AppColors.blue),
          ),
        ),
        SectionTitle(appText('Action Plan Summary', 'ملخص خطة التعامل')),
        Row(
          children: [
            Expanded(
              child: AppCard(
                color: Color(0xFFF0FDF4),
                child: Text(
                  'Green Zone\nPEF >80%',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            Expanded(
              child: AppCard(
                color: Color(0xFFFFFBEB),
                child: Text(
                  'Yellow Zone\nPEF 50–80%',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            Expanded(
              child: AppCard(
                color: Color(0xFFFEF2F2),
                child: Text('Red Zone\nPEF <50%', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
        SectionTitle(
          appText('Peak Flow Logs (Last 20)', 'سجلات ذروة التدفق (آخر 20)'),
        ),
        AppCard(
          child: Center(
            child: Text(appText('No records found.', 'لا توجد سجلات')),
          ),
        ),
        SectionTitle(appText('Symptom Logs', 'سجلات الأعراض')),
        AppCard(
          child: Center(
            child: Text(appText('No records found.', 'لا توجد سجلات')),
          ),
        ),
        SectionTitle(appText('Medication Logs', 'سجلات الأدوية')),
        AppCard(
          child: Center(
            child: Text(appText('No records found.', 'لا توجد سجلات')),
          ),
        ),
        SizedBox(height: 24),
        Text(
          appText(
            'Generated by Asthma Management App. Data is patient-reported and does not constitute a medical diagnosis.',
            'تم إنشاء التقرير بواسطة تطبيق إدارة الربو. البيانات مقدمة من المريض ولا تمثل تشخيصاً طبياً',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    ),
  );
}

class MedicationScreen extends StatefulWidget {
  const MedicationScreen({super.key});

  @override
  State<MedicationScreen> createState() => _MedicationScreenState();
}

class _MedicationScreenState extends State<MedicationScreen> {
  final medication = TextEditingController();
  final dosage = TextEditingController();
  final notes = TextEditingController();
  final repository = HealthRepository();
  bool saving = false;

  @override
  void dispose() {
    medication.dispose();
    dosage.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await repository.addMedication(
        medication.text,
        dosage.text,
        notes.text.trim().isEmpty ? null : notes.text,
      );
      medication.clear();
      dosage.clear();
      notes.clear();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(appText('Medication saved', '?? ??? ??????'))),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(SupabaseService.readableError(e))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: appText('Medications', 'الأدوية'),
    subtitle: appText(
      'Record your medication and dosage',
      'سجّل الدواء والجرعة',
    ),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            appText('Add Medication', 'إضافة دواء'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SizedBox(height: 16),
          TextField(
            controller: medication,
            decoration: InputDecoration(
              labelText: appText('Medication name', 'اسم الدواء'),
            ),
          ),
          SizedBox(height: 12),
          TextField(
            controller: dosage,
            decoration: InputDecoration(labelText: appText('Dosage', 'الجرعة')),
          ),
          SizedBox(height: 12),
          TextField(
            controller: notes,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: appText('Notes (optional)', 'ملاحظات (اختياري)'),
            ),
          ),
          SizedBox(height: 16),
          PrimaryButton(
            text: saving
                ? appText('Saving…', 'جارٍ الحفظ…')
                : appText('Save Medication', 'حفظ الدواء'),
            onPressed: saving ? null : () => _save(context),
          ),
        ],
      ),
    ),
  );
}