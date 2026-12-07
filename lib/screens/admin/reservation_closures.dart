import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/services/api_client.dart';

Future<void> showReservationClosures(BuildContext context, {required String? token, required DateTime date, required List<dynamic> courts}) async {
  await showDialog<void>(context:context,builder:(_)=>_ClosuresDialog(token:token,date:date,courts:courts));
}
class _ClosuresDialog extends StatefulWidget {
  final String? token; final DateTime date; final List<dynamic> courts;
  const _ClosuresDialog({required this.token,required this.date,required this.courts});
  @override State<_ClosuresDialog> createState()=>_ClosuresDialogState();
}
class _ClosuresDialogState extends State<_ClosuresDialog> {
  late DateTime start,end;
  int court=0; bool busy=false,loading=true;
  String? error,notice; List<dynamic> rows=[];
  final reason=TextEditingController();
  final fmt=DateFormat('yyyy-MM-dd HH:mm');
  @override void initState(){super.initState();start=DateUtils.dateOnly(widget.date);end=start.add(const Duration(days:1,minutes:30));load();}
  @override void dispose(){reason.dispose();super.dispose();}
  Future<void> load() async {try{final r=await ApiClient.get('closures.php',token:widget.token);if(mounted)setState((){rows=List.from(r['closures']);loading=false;});}catch(e){if(mounted)setState((){error='$e';loading=false;});}}
  Future<void> pick(bool first) async {
    final old=first?start:end;
    final d=await showDatePicker(context:context,initialDate:old,firstDate:DateTime(2020),lastDate:DateTime(2050));
    if(d==null||!mounted)return;
    final t=await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(old));
    if(t==null||!mounted)return;
    setState((){final v=DateTime(d.year,d.month,d.day,t.hour,t.minute);if(first){start=v;if(!end.isAfter(start))end=start.add(const Duration(hours:24));}else{end=v;}});
  }
  Future<void> mutate(Map<String,dynamic> body) async {
    if(busy)return;
    setState((){busy=true;error=null;notice=null;});
    try{final r=await ApiClient.post('closures.php',body,token:widget.token);if(!mounted)return;
      setState((){notice=body['action']=='close'?'Fermeture enregistrée. ${r['existing_bookings']??0} réservation(s) existante(s) conservée(s).':'Fermeture supprimée. Les créneaux non bloqués sont rouverts.';if(body['action']=='close')reason.clear();});await load();
    }catch(e){if(mounted)setState(()=>error=e is ApiException?e.message:'Impossible de modifier les fermetures.');}finally{if(mounted)setState(()=>busy=false);}
  }
  String courtName(dynamic value)=>value==null?'Tous les terrains':widget.courts.where((c)=>'${c['id']}'=='$value').map((c)=>'${c['name']}').firstOrNull??'Terrain $value';
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:AlertDialog(
    title:const Row(children:[Icon(Icons.event_busy_outlined),SizedBox(width:10),Expanded(child:Text('Fermeture des réservations'))]),
    content:SizedBox(width:560,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      const Text('Bloquez les nouvelles réservations pour un tournoi, un jour de repos ou une maintenance. Les réservations confirmées sont conservées.'),const SizedBox(height:16),
      DropdownButtonFormField<int>(value:court,isExpanded:true,decoration:const InputDecoration(labelText:'Terrain'),items:[const DropdownMenuItem(value:0,child:Text('Tous les terrains')),for(final c in widget.courts)DropdownMenuItem(value:int.parse('${c['id']}'),child:Text('${c['name']}'))],onChanged:busy?null:(v)=>setState(()=>court=v??0)),
      const SizedBox(height:8),OutlinedButton.icon(onPressed:busy?null:()=>pick(true),icon:const Icon(Icons.calendar_today),label:Text('Début : ${fmt.format(start)}')),
      OutlinedButton.icon(onPressed:busy?null:()=>pick(false),icon:const Icon(Icons.access_time),label:Text('Fin : ${fmt.format(end)}')),
      const SizedBox(height:8),TextField(controller:reason,enabled:!busy,maxLength:200,decoration:const InputDecoration(labelText:'Motif',hintText:'Tournoi, jour de repos, maintenance…',border:OutlineInputBorder()),onChanged:(_)=>setState((){})),
      FilledButton.icon(onPressed:busy||!end.isAfter(start)||reason.text.trim().isEmpty?null:()=>mutate({'action':'close','court_id':court,'start':fmt.format(start),'end':fmt.format(end),'reason':reason.text.trim()}),icon:const Icon(Icons.lock_outline),label:const Text('Fermer les réservations')),
      if(busy||loading)const LinearProgressIndicator(),if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),if(notice!=null)Text(notice!),
      const Divider(height:30),Text('Fermetures enregistrées',style:Theme.of(context).textTheme.titleMedium),
      if(!loading&&rows.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Aucune fermeture')),
      for(final r in rows)Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${r['reason']}',style:const TextStyle(fontWeight:FontWeight.bold)),Text(courtName(r['court_id'])),Text('${r['starts_at']} → ${r['ends_at']}'),Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:busy?null:()async{final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Rouvrir cette période ?'),content:const Text('Les créneaux encore libres pourront être réservés.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Rouvrir'))]));if(ok==true&&mounted)await mutate({'action':'reopen','id':r['id']});},icon:const Icon(Icons.lock_open),label:const Text('Rouvrir')))])))
    ]))),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:const Text('Terminer'))]));
}
