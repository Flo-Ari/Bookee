String money(int cents) => (cents / 100).toStringAsFixed(2);
String dateKey(DateTime t) => '${t.year.toString().padLeft(4,'0')}-${t.month.toString().padLeft(2,'0')}-${t.day.toString().padLeft(2,'0')}';

int? parseMoney(String value) {
  final match = RegExp(r'^(\d{1,10})(?:\.(\d{1,2}))?$').firstMatch(value.trim());
  if (match == null) return null;
  final cents = int.parse(match.group(1)!) * 100 +
      int.parse((match.group(2) ?? '').padRight(2, '0'));
  return cents > 0 ? cents : null;
}

class LedgerEntry {
  final String id, type, category, note, date;
  final int cents;
  const LedgerEntry({required this.id, required this.type, required this.category,
    required this.note, required this.date, required this.cents});
  factory LedgerEntry.fromMap(Map<String, Object?> m) => LedgerEntry(
    id: m['id'] as String, type: m['type'] as String, category: m['category'] as String,
    note: m['note'] as String, date: m['date'] as String, cents: m['cents'] as int);
  Map<String,Object?> toMap() => {'id':id,'type':type,'category':category,
    'note':note,'date':date,'cents':cents};
}

class HistoricAmount {
  final int year, cents;
  final String category;
  const HistoricAmount(this.year, this.category, this.cents);
  factory HistoricAmount.fromMap(Map<String,Object?> m) =>
    HistoricAmount(m['year'] as int,m['category'] as String,m['cents'] as int);
  Map<String,Object?> toMap() => {'year':year,'category':category,'cents':cents};
}

class LedgerSnapshot {
  final List<HistoricAmount> history;
  final List<LedgerEntry> entries;
  final Map<String,List<String>> categories;
  const LedgerSnapshot(this.history,this.entries,this.categories);
}

class LedgerPeriod {
  final String kind;
  final DateTime anchor;
  const LedgerPeriod(this.kind,this.anchor);
  DateTime get start {
    if (kind == '年') return DateTime(anchor.year);
    if (kind == '月') return DateTime(anchor.year,anchor.month);
    final day = DateTime(anchor.year,anchor.month,anchor.day);
    return DateTime(day.year,day.month,day.day-(day.weekday-1));
  }
  DateTime get end {
    if (kind == '年') return DateTime(anchor.year+1);
    if (kind == '月') return DateTime(anchor.year,anchor.month+1);
    return DateTime(start.year,start.month,start.day+7);
  }
  bool contains(String iso) => iso.compareTo(dateKey(start))>=0 && iso.compareTo(dateKey(end))<0;
  LedgerPeriod shift(int n) => LedgerPeriod(kind,kind=='年' ? DateTime(anchor.year+n,1,1) :
    kind=='月' ? DateTime(anchor.year,anchor.month+n,1) : DateTime(anchor.year,anchor.month,anchor.day+7*n));
  String get label => kind=='年' ? '${anchor.year} 年' : kind=='月' ? '${anchor.year} 年 ${anchor.month} 月' :
    '${start.month}月${start.day}日 – ${end.subtract(const Duration(days:1)).month}月${end.subtract(const Duration(days:1)).day}日';
}

Map<String,int> totalsFor(LedgerSnapshot snap, LedgerPeriod period, String type) {
  final totals = <String,int>{};
  void add(String category,int amount) => totals.update(category,(v)=>v+amount,ifAbsent:()=>amount);
  for (final e in snap.entries) {
    if(e.type==type && period.contains(e.date)) add(e.category,e.cents);
  }
  if (type=='expense' && period.kind=='年') {
    for(final h in snap.history) { if(h.year==period.anchor.year) add(h.category,h.cents); }
  }
  return totals;
}
