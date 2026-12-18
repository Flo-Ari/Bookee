/// A decimal keypad draft. All arithmetic takes place in integer cents.
/// No platform input method or floating-point evaluation is needed.
class AmountDraft {
  static const maxCents=999999999999;
  final String expression;
  const AmountDraft([this.expression='']);

  static final _operand = RegExp(r'^\d{1,10}(?:\.\d{0,2})?$');
  static final _complete = RegExp(r'^\d{1,10}(?:\.\d{0,2})?(?:[+-]\d{1,10}(?:\.\d{0,2})?)*$');
  bool get hasOperation => expression.contains('+') || expression.contains('-');

  int? get evaluatedCents {
    if (!_complete.hasMatch(expression)) return null;
    var sum=0;
    for(final match in RegExp(r'([+-]?)(\d{1,10}(?:\.\d{0,2})?)').allMatches(expression)) {
      final pieces=match[2]!.split('.');
      final cents=int.parse(pieces.first)*100+
          (pieces.length==2?int.parse(pieces[1].padRight(2,'0')):0);
      sum+=match[1]=='-'?-cents:cents;
    }
    return sum;
  }

  int? get validCents {
    final cents=evaluatedCents;
    return cents!=null&&cents>0&&cents<=maxCents?cents:null;
  }

  AmountDraft press(String key) {
    if(key=='clear')return const AmountDraft();
    if(key=='backspace')return expression.isEmpty?this:AmountDraft(expression.substring(0,expression.length-1));
    if(expression.length>=64)return this;
    if(key=='+'||key=='-') {
      if(expression.isEmpty)return this;
      if(expression.endsWith('+')||expression.endsWith('-')){
        return AmountDraft(expression.substring(0,expression.length-1)+key);
      }
      return evaluatedCents==null?this:AmountDraft(expression+key);
    }
    if(key!='.'&&!RegExp(r'^\d$').hasMatch(key))return this;
    final start=expression.lastIndexOf(RegExp(r'[+-]'))+1;
    final prefix=expression.substring(0,start), current=expression.substring(start);
    String next;
    if(key=='.') {
      if(current.contains('.'))return this;
      next=current.isEmpty?'0.':current+'.';
    }else{
      next=current=='0'?key:current+key;
    }
    return _operand.hasMatch(next)?AmountDraft(prefix+next):this;
  }
}
