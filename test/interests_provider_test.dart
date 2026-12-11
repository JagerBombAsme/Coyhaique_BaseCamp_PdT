import 'package:coyhaique_basecamp_pt/core/providers/interests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Intereses por cuenta (HU-21, corrección del 11-12-2026): el invitado no
/// guarda intereses ni hereda los de la última cuenta del teléfono.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Deja terminar la carga asíncrona del notificador.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('el invitado no guarda intereses en el teléfono', () async {
    SharedPreferences.setMockInitialValues({});
    final guest = InterestsNotifier(userId: null);
    await settle();

    guest.toggle('cat-1');
    await settle();

    expect(guest.state, {'cat-1'});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('declared_interests')),
        isEmpty);
  });

  test('una cuenta guarda y recupera sus intereses', () async {
    SharedPreferences.setMockInitialValues({});
    final first = InterestsNotifier(userId: 'u1');
    await settle();
    first.toggle('cat-1');
    await settle();

    final again = InterestsNotifier(userId: 'u1');
    await settle();
    expect(again.state, {'cat-1'});
  });

  test('el invitado parte sin intereses aunque una cuenta los tenga', () async {
    SharedPreferences.setMockInitialValues({
      InterestsNotifier.keyFor('u1'): ['cat-1'],
    });
    final guest = InterestsNotifier(userId: null);
    await settle();
    expect(guest.state, isEmpty);
  });

  test('la clave antigua pasa a la cuenta con sesión y se borra', () async {
    SharedPreferences.setMockInitialValues({
      'declared_interests': ['cat-1', 'cat-2'],
    });
    final user = InterestsNotifier(userId: 'u1');
    await settle();
    await settle();

    expect(user.state, {'cat-1', 'cat-2'});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('declared_interests'), isFalse);
  });

  test('con la clave antigua, el invitado la borra sin usarla', () async {
    SharedPreferences.setMockInitialValues({
      'declared_interests': ['cat-1'],
    });
    final guest = InterestsNotifier(userId: null);
    await settle();
    await settle();

    expect(guest.state, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('declared_interests'), isFalse);
  });
}
