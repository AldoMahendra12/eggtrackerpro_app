import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/invoice.dart';

class InvoiceRepository {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _uid => _auth.currentUser!.uid;

  CollectionReference get _col =>
      _db.collection('users').doc(_uid).collection('invoices');

  Stream<List<Invoice>> watchInvoices() =>
      _col.orderBy('date', descending: true).snapshots().map((s) => s.docs
          .map((d) => Invoice.fromMap(d.data() as Map<String, dynamic>))
          .toList());

  Future<void> addInvoice(Invoice invoice) =>
      _col.doc(invoice.id).set(invoice.toMap());

  Future<void> updateInvoice(Invoice invoice) =>
      _col.doc(invoice.id).update(invoice.toMap());

  Future<void> markAsPaid(String id) =>
      _col.doc(id).update({'status': InvoiceStatus.paid.name});

  Future<void> deleteInvoice(String id) => _col.doc(id).delete();

  // Generates INV-2026-001, INV-2026-002, etc.
  Future<String> generateInvoiceNumber() async {
    final year = DateTime.now().year;
    final snap = await _col
        .where('invoice_number', isGreaterThanOrEqualTo: 'INV-$year-')
        .where('invoice_number', isLessThan: 'INV-${year + 1}-')
        .get();
    final count = snap.docs.length + 1;
    return 'INV-$year-${count.toString().padLeft(3, '0')}';
  }
}
