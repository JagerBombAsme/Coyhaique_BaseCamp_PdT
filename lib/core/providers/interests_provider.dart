import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth/auth_user_provider.dart';
import 'supabase_provider.dart';

/// Cuenta dueña de los intereses: el id del usuario con sesión, o null si se
/// usa la app como invitado.
///
/// Mientras el flujo de sesión aún no entrega su primer valor, se usa la
/// sesión que Supabase ya tiene en memoria. Así, al abrir la app con una
/// cuenta, los intereses no se cargan primero como invitado.
final interestsOwnerProvider = Provider<String?>((ref) {
  final auth = ref.watch(authUserProvider);
  if (auth.hasValue) return auth.value?.id;
  return ref.read(supabaseClientProvider).auth.currentUser?.id;
});

/// Intereses declarados por el usuario (HU-21): identificadores de
/// categories_v2.
///
/// Se guardan solo en el teléfono (decisión del 27-10-2026). No se envían a
/// Supabase ni se infieren del comportamiento del usuario. Los usa la
/// propuesta de itinerario (HU-07) y la pantalla de inicio.
///
/// Corrección del 11-12-2026: los intereses se guardan **por cuenta**. Como
/// invitado se pueden elegir en «Arma tu día», pero valen solo mientras la app
/// está abierta: no se guardan y no se heredan de la última cuenta que usó el
/// teléfono. Al cerrar sesión, la app vuelve a partir sin intereses.
final interestsProvider =
    StateNotifierProvider<InterestsNotifier, Set<String>>((ref) {
      return InterestsNotifier(userId: ref.watch(interestsOwnerProvider));
    });

class InterestsNotifier extends StateNotifier<Set<String>> {
  InterestsNotifier({required this.userId}) : super(const {}) {
    _load();
  }

  /// Cuenta dueña de estos intereses; null para el invitado.
  final String? userId;

  /// Clave antigua, común a todo el teléfono (hasta el 11-12-2026).
  static const String _legacyKey = 'declared_interests';

  /// Clave de los intereses de una cuenta.
  static String keyFor(String userId) => 'declared_interests_$userId';

  /// Si es invitado, los intereses no se guardan en el teléfono.
  bool get isGuest => userId == null;

  /// Si el usuario cambió los intereses antes de que terminara la carga.
  bool _touched = false;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = userId;

      // La clave antigua no sabe de quién era. Pasa a la cuenta con sesión
      // (si aún no tiene intereses propios) y se borra, para que un invitado
      // nunca vea los intereses de otra persona.
      final legacy = prefs.getStringList(_legacyKey);
      if (legacy != null) {
        if (id != null && !prefs.containsKey(keyFor(id))) {
          await prefs.setStringList(keyFor(id), legacy);
        }
        await prefs.remove(_legacyKey);
      }

      if (id == null) return;
      final saved = prefs.getStringList(keyFor(id));
      if (saved != null && mounted && !_touched) state = saved.toSet();
    } catch (_) {
      // Sin preferencias guardadas: se parte sin intereses.
    }
  }

  Future<void> _save() async {
    final id = userId;
    if (id == null) return; // Invitado: solo en memoria.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(keyFor(id), state.toList()..sort());
    } catch (_) {
      // Si no se puede guardar, el cambio vale solo para esta sesión.
    }
  }

  void toggle(String categoryId) {
    _touched = true;
    final next = {...state};
    if (!next.remove(categoryId)) next.add(categoryId);
    state = next;
    _save();
  }

  void setAll(Set<String> categoryIds) {
    _touched = true;
    state = {...categoryIds};
    _save();
  }

  void clear() => setAll(const {});
}
