import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Suivi moto',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0F6E56), useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF0F6E56),
            useMaterial3: true,
            brightness: Brightness.dark),
        home: const Home(),
      );
}

String fmt(num n) {
  final s = n.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return (n < 0 ? '-' : '') + b.toString();
}

String newId() => DateTime.now().microsecondsSinceEpoch.toString();

class Bike {
  String id, name, plate, model, mode; // mode: daily | contract | both
  double share, rate; // share = % reversé au livreur, rate = versement/jour
  Bike(this.id, this.name,
      {this.plate = '', this.model = '', this.mode = 'daily', this.share = 60, this.rate = 7000});
  Map toJson() => {
        'id': id, 'name': name, 'plate': plate, 'model': model,
        'mode': mode, 'share': share, 'rate': rate
      };
  factory Bike.from(Map m) => Bike(m['id'], m['name'],
      plate: m['plate'], model: m['model'], mode: m['mode'],
      share: (m['share'] as num).toDouble(), rate: (m['rate'] as num).toDouble());
}

class Tx {
  String id, bike, type, cat, note, ck; // type: in | out
  double amt;
  DateTime date;
  Tx({required this.id, required this.bike, required this.type, required this.cat,
      required this.amt, required this.date, this.note = '', this.ck = ''});
  Map toJson() => {
        'id': id, 'bike': bike, 'type': type, 'cat': cat, 'amt': amt,
        'date': date.toIso8601String(), 'note': note, 'ck': ck
      };
  factory Tx.from(Map m) => Tx(
      id: m['id'], bike: m['bike'], type: m['type'], cat: m['cat'],
      amt: (m['amt'] as num).toDouble(), date: DateTime.parse(m['date']),
      note: m['note'], ck: m['ck']);
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Bike> bikes = [];
  List<Tx> txs = [];
  String cur = '';
  int tab = 0;
  SharedPreferences? p;
  // Comparateur : tarif/jour, jours/sem, impayés %, revenu contrat/sem, % reversé, carburant, entretien
  List<double> cmp = [7000, 5, 10, 60000, 60, 10000, 3000];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    p = await SharedPreferences.getInstance();
    final s = p!.getString('data');
    if (s != null) {
      final m = jsonDecode(s);
      bikes = [for (final b in m['b']) Bike.from(b)];
      txs = [for (final t in m['t']) Tx.from(t)];
      cur = m['c'];
    }
    if (bikes.isEmpty) {
      bikes = [Bike('1', 'Ma moto')];
      cur = '1';
    }
    setState(() {});
  }

  void _save() {
    p?.setString('data', jsonEncode({'b': bikes, 't': txs, 'c': cur}));
    setState(() {});
  }

  Bike get b => bikes.firstWhere((x) => x.id == cur, orElse: () => bikes.first);
  List<Tx> get mine => txs.where((t) => t.bike == b.id).toList()
    ..sort((x, y) => y.date.compareTo(x.date));
  double net(Iterable<Tx> l) => l.fold(0.0, (s, t) => s + (t.type == 'in' ? t.amt : -t.amt));
  double sumOf(Iterable<Tx> l, String type) =>
      l.where((t) => t.type == type).fold(0.0, (s, t) => s + t.amt);

  Future<List<String>?> _ask(String title, List<String> labels,
      {List<String>? init, Set<int> nums = const {}}) {
    final cs = [for (var i = 0; i < labels.length; i++) TextEditingController(text: init?[i] ?? '')];
    return showDialog<List<String>>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < labels.length; i++)
              TextField(
                controller: cs[i],
                decoration: InputDecoration(labelText: labels[i]),
                keyboardType: nums.contains(i) ? TextInputType.number : TextInputType.text,
              )
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(d, [for (final c in cs) c.text.trim()]),
              child: const Text('OK')),
        ],
      ),
    );
  }

  String _mode(String s) {
    final l = s.toLowerCase();
    if (l.contains('deux') || l.contains('both')) return 'both';
    if (l.contains('contrat') || l.contains('contract')) return 'contract';
    return 'daily';
  }

  static const modeLabel = {'daily': 'journalier', 'contract': 'contrats', 'both': 'journalier + contrats'};

  Future<void> _bikeDialog([Bike? e]) async {
    final r = await _ask(e == null ? 'Nouvelle moto' : 'Modifier la moto',
        ['Nom', 'Plaque', 'Marque / modèle', 'Versement par jour (FCFA)', '% reversé au livreur sur contrat',
          'Mode : journalier, contrat ou deux'],
        init: e == null
            ? null
            : [e.name, e.plate, e.model, '${e.rate.round()}', '${e.share.round()}', modeLabel[e.mode]!],
        nums: {3, 4});
    if (r == null || r[0].isEmpty) return;
    final x = e ?? Bike(newId(), r[0]);
    x.name = r[0];
    x.plate = r[1];
    x.model = r[2];
    x.rate = double.tryParse(r[3]) ?? x.rate;
    x.share = double.tryParse(r[4]) ?? x.share;
    x.mode = _mode(r[5]);
    if (e == null) {
      bikes.add(x);
      cur = x.id;
    }
    _save();
  }

  Future<void> _txDialog(String type) async {
    final r = await _ask(type == 'in' ? 'Nouvelle entrée' : 'Nouvelle sortie',
        ['Montant (FCFA)', 'Catégorie (ex. versement, assurance, vidange)', 'Note'],
        nums: {0});
    final a = r == null ? null : double.tryParse(r[0]);
    if (a == null || a <= 0) return;
    txs.add(Tx(id: newId(), bike: b.id, type: type, cat: r![1].isEmpty ? 'Autre' : r[1],
        amt: a, date: DateTime.now(), note: r[2]));
    _save();
  }

  Future<void> _contractDialog() async {
    final r = await _ask('Contrat de livraison', ['Client / contrat', 'Montant reçu (FCFA)'], nums: {1});
    final a = r == null ? null : double.tryParse(r[1]);
    if (a == null || a <= 0) return;
    final ck = newId(), now = DateTime.now();
    txs.add(Tx(id: newId(), bike: b.id, type: 'in', cat: 'Paiement contrat', amt: a, date: now, note: r![0], ck: ck));
    txs.add(Tx(id: newId(), bike: b.id, type: 'out', cat: 'Reversement livreur (contrat)',
        amt: (a * b.share / 100).roundToDouble(), date: now, note: r[0], ck: ck));
    _save();
  }

  Future<void> _confirmDeleteTx(Tx t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Supprimer cette opération ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Non')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      txs.removeWhere((x) => x == t || (t.ck.isNotEmpty && x.ck == t.ck));
      _save();
    }
  }

  Widget _kpi(String l, double v, {bool color = false}) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(fmt(v),
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold,
                      color: color ? (v >= 0 ? Colors.green : Colors.red) : null)),
            ]),
          ),
        ),
      );

  Widget _homePage() {
    final t = mine;
    final now = DateTime.now();
    final m = t.where((x) => x.date.year == now.year && x.date.month == now.month);
    return ListView(padding: const EdgeInsets.all(12), children: [
      Text(b.name, style: Theme.of(context).textTheme.titleLarge),
      Text('${b.plate.isEmpty ? 'sans plaque' : b.plate} · ${modeLabel[b.mode]}'),
      const SizedBox(height: 8),
      const Text('Ce mois-ci'),
      Row(children: [_kpi('Entrées', sumOf(m, 'in')), _kpi('Sorties', sumOf(m, 'out'))]),
      Row(children: [_kpi('Solde du mois', net(m), color: true), _kpi('Solde total', net(t), color: true)]),
      const SizedBox(height: 8),
      Row(children: [_kpi('Toutes les motos', net(txs), color: true)]),
    ]);
  }

  Widget _bikesPage() => ListView(padding: const EdgeInsets.all(12), children: [
        for (final x in bikes)
          Card(
            color: x.id == cur ? Theme.of(context).colorScheme.primaryContainer : null,
            child: ListTile(
              onTap: () => setState(() => cur = x.id),
              leading: Icon(x.id == cur ? Icons.check_circle : Icons.two_wheeler),
              title: Text(x.name),
              subtitle: Text(
                  '${x.plate.isEmpty ? 'sans plaque' : x.plate} · ${modeLabel[x.mode]}\nNet : ${fmt(net(txs.where((t) => t.bike == x.id)))} FCFA'),
              isThreeLine: true,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => _bikeDialog(x)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    if (bikes.length < 2) return;
                    bikes.remove(x);
                    txs.removeWhere((t) => t.bike == x.id);
                    if (cur == x.id) cur = bikes.first.id;
                    _save();
                  },
                ),
              ]),
            ),
          ),
        FilledButton.icon(
            onPressed: () => _bikeDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Enregistrer une nouvelle moto')),
      ]);

  Widget _opsPage() {
    final t = mine;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(spacing: 8, children: [
          FilledButton(onPressed: () => _txDialog('in'), child: const Text('+ Entrée')),
          FilledButton.tonal(onPressed: () => _txDialog('out'), child: const Text('+ Sortie')),
          OutlinedButton(onPressed: _contractDialog, child: const Text('+ Contrat')),
        ]),
      ),
      Expanded(
        child: t.isEmpty
            ? const Center(child: Text('Aucune opération'))
            : ListView(children: [
                for (final x in t)
                  ListTile(
                    title: Text(x.cat),
                    subtitle: Text(
                        '${x.date.day.toString().padLeft(2, '0')}/${x.date.month.toString().padLeft(2, '0')}${x.note.isEmpty ? '' : ' · ${x.note}'}'),
                    trailing: Text('${x.type == 'in' ? '+' : '-'}${fmt(x.amt)}',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: x.type == 'in' ? Colors.green : Colors.red)),
                    onLongPress: () => _confirmDeleteTx(x),
                  ),
              ]),
      ),
      const Padding(padding: EdgeInsets.all(6), child: Text('Appui long sur une ligne pour la supprimer', style: TextStyle(fontSize: 12))),
    ]);
  }

  Widget _cmpPage() {
    const labels = [
      'Versement / jour (A)', 'Jours / semaine (A)', 'Risque d\u2019impayés % (A)',
      'Revenu du contrat / semaine (B)', '% reversé au livreur (B)',
      'Carburant à ta charge / sem. (B)', 'Entretien / semaine (A et B)'
    ];
    final c = cmp;
    const w = 4.33;
    final fixe = c[0] * c[1] * (1 - c[2] / 100);
    final pa = fixe - c[6];
    final pc = c[3] * (1 - c[4] / 100) - c[5] - c[6];
    final be = c[3] > 0 ? (1 - (fixe + c[5]) / c[3]) * 100 : 0;
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Text('A = location à versement fixe. B = contrat payé à toi, dont tu reverses une part au livreur.'),
      for (var i = 0; i < labels.length; i++)
        TextFormField(
          key: ValueKey(labels[i]),
          initialValue: c[i].round().toString(),
          decoration: InputDecoration(labelText: labels[i]),
          keyboardType: TextInputType.number,
          onChanged: (v) => setState(() => cmp[i] = double.tryParse(v) ?? 0),
        ),
      const SizedBox(height: 8),
      Row(children: [_kpi('A · Fixe (net/mois)', pa * w, color: true), _kpi('B · Contrat (net/mois)', pc * w, color: true)]),
      Text(pa >= pc
          ? 'La location fixe rapporte environ ${fmt((pa - pc) * w)} FCFA de plus par mois.'
          : 'Le contrat rapporte environ ${fmt((pc - pa) * w)} FCFA de plus par mois.'),
      const SizedBox(height: 6),
      Text('Le contrat est meilleur si tu reverses moins de ${be.round()} % au livreur.'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (bikes.isEmpty) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = [_homePage(), _bikesPage(), _opsPage(), _cmpPage()];
    return Scaffold(
      appBar: AppBar(title: Text(['Accueil', 'Mes motos', 'Opérations', 'Comparer'][tab])),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.two_wheeler), label: 'Motos'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Opérations'),
          NavigationDestination(icon: Icon(Icons.balance), label: 'Comparer'),
        ],
      ),
    );
  }
}
