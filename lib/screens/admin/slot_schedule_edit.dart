import 'package:flutter/material.dart';
import '../../core/services/api_client.dart';

int _minutes(String t) => int.parse(t.substring(0,2))*60+int.parse(t.substring(3,5));
String _clock(int m) => '${((m%1440)~/60).toString().padLeft(2,'0')}:${(m%60).toString().padLeft(2,'0')}';
List<String> shiftedSlots(List<String> starts, int index, int minute) {
  final m=starts.map(_minutes).toList();
  final delta=minute-m[index];
  for(var i=index;i<m.length;i++) {m[i]+=delta;}
  for(var i=index-1;i>=0;i--) {if(m[i]>m[i+1]-90)m[i]=m[i+1]-90;}
  if(m.any((x)=>x<0||x>=1440)) throw const FormatException('Un début de match sort de la journée.');
  if(m.length>1&&1440+m.first-m.last<90) throw const FormatException('Chevauchement avec le lendemain.');
  return m.map(_clock).toList();
}
Future<bool> editCalendarSlot(BuildContext context, {required String? token,required int courtId,required String start,required String courtName}) async {
  try {
    final r=await ApiClient.get('schedule.php?action=list',token:token);
    if(!context.mounted)return false;
    final court=(r['courts'] as List).firstWhere((c)=>'${c['id']}'=='$courtId');
    final starts=List<String>.from(court['starts'] as List);
    final index=starts.indexOf(start);
    if(index<0)throw const FormatException('Créneau modifié. Actualisez le planning.');
    final initial=_minutes(start);
    final time=await showTimePicker(context:context,initialTime:TimeOfDay(hour:initial~/60,minute:initial%60),builder:(ctx,child)=>MediaQuery(data:MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat:true),child:child!));
    if(time==null||!context.mounted)return false;
    final minute=time.hour*60+time.minute;
    if(minute==initial)return false;
    final next=List<String>.from(starts);
    next[index]=_clock(minute);
    next.sort();
    final minutes=next.map(_minutes).toList();
    for(var i=1;i<minutes.length;i++){if(minutes[i]-minutes[i-1]<90)throw const FormatException('Deux créneaux se chevauchent. Modifiez le planning complet dans Réglages.');}
    if(minutes.length>1&&1440+minutes.first-minutes.last<90)throw const FormatException('Chevauchement avec le lendemain.');
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('Modifier les horaires · $courtName'),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Modification du planning quotidien pour toutes les dates. Les réservations confirmées restent inchangées et bloquent les créneaux en conflit.'),const SizedBox(height:12),for(var i=0;i<starts.length;i++) if(i==index) Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Wrap(spacing:8,runSpacing:4,children:[Text('${starts[i]} – ${_clock(_minutes(starts[i])+90)}'),const Icon(Icons.arrow_forward,size:16),Text('${_clock(minute)} – ${_clock(minute+90)}',style:TextStyle(fontWeight:minute!=initial?FontWeight.bold:FontWeight.normal,color:minute!=initial?Theme.of(ctx).colorScheme.primary:null))]))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Appliquer'))]));
    if(confirmed!=true||!context.mounted)return false;
    await ApiClient.post('schedule.php?action=save',{'court_id':courtId,'starts':next,'expected':starts},token:token);
    if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Horaires mis à jour.')));
    return true;
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));return false;}
}
