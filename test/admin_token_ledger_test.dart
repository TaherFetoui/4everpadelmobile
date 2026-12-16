import 'package:flutter_test/flutter_test.dart';
import 'package:forever_padel/core/services/api_client.dart';
import 'package:forever_padel/screens/admin/admin_token_ledger_screen.dart';

void main() {
  test('token ledger route is protected by the clients permission', () {
    expect(adminTokenLedgerRoute, '/admin/historique-jetons');
    expect(AuthState.adminRoutes[adminTokenLedgerRoute], 'clients');
  });

  test('token ledger labels every transaction type', () {
    expect(tokenTransactionTypeLabel('purchase'), 'Achat de jetons');
    expect(tokenTransactionTypeLabel('consume'), 'Utilisation · réservation');
    expect(tokenTransactionTypeLabel('restore'), 'Jetons restitués');
    expect(tokenTransactionTypeLabel('adjustment'), 'Ajustement manuel');
  });
}
