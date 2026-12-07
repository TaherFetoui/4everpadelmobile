import 'package:flutter/foundation.dart';
import '../core/services/notification_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/api_client.dart';

class AdminAlerts extends StatefulWidget {
 final AuthState auth;
 final bool sidebar;
 const AdminAlerts({super.key,required this.auth,this.sidebar=false});
 @override State<AdminAlerts> createState()=>_AlertsState();
}
class _AlertsState extends State<AdminAlerts>{
 List<dynamic> items=[];int unread=0,last=0;bool ready=false,busy=false;Timer? timer;String? error;
 @override void initState(){super.initState();load();timer=Timer.periodic(const Duration(seconds:12),(_)=>load());}
 @override void dispose(){timer?.cancel();super.dispose();}
 Future<void> load() async {if(busy||!widget.auth.isAdmin)return;busy=true;try{final r=await ApiClient.get('notifications.php?action=list',token:widget.auth.token);if(!mounted)return;final a=List<dynamic>.from(r['items']);final top=a.isEmpty?0:int.parse('${a.first['id']}');if(ready&&top>last){ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text('${a.first['title']} · ${a.first['body']}')));}setState((){items=a;unread=int.parse('${r['unread']}');last=top;ready=true;error=null;});}catch(e){if(mounted)setState(()=>error='Notifications indisponibles');}finally{busy=false;}}
 Future<void> mark(dynamic n)async{await ApiClient.post('notifications.php?action=read',{'id':n['id']},token:widget.auth.token);await load();}
 Future<void> open()async{await load();if(!mounted)return;await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text('Notifications · $unread non lues'),content:SizedBox(width:460,height:420,child:error!=null?Text(error!):items.isEmpty?const Center(child:Text('Aucune notification')):ListView.builder(itemCount:items.length,itemBuilder:(_,i){final n=items[i];return ListTile(leading:Icon(n['kind']=='booking'?Icons.calendar_today:n['kind']=='user'?Icons.person_add:Icons.toll),title:Text('${n['title']}',style:TextStyle(fontWeight:'${n['is_read']}'=='1'?FontWeight.normal:FontWeight.bold)),subtitle:Text('${n['body']}\n${n['created_at']}'),onTap:()async{try{await mark(n);if(!ctx.mounted||!mounted)return;Navigator.pop(ctx);context.go(n['kind']=='booking'?'/admin/reservations':'/admin/utilisateurs');}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Action impossible.')));}}); })),actions:[if(kIsWeb) TextButton(onPressed:()async{try{final ok=await NotificationService.enableWeb(widget.auth);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ok?'Push activé':'Configuration Firebase ou autorisation manquante.')));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Push indisponible.')));}},child:const Text('Activer les push')),TextButton(onPressed:()async{try{await ApiClient.post('notifications.php?action=read_all',{},token:widget.auth.token);await load();if(ctx.mounted)Navigator.pop(ctx);}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Action impossible.')));}},child:const Text('Tout marquer comme lu')),TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer'))]));}
 @override Widget build(BuildContext context) { Theme.of(context); final bell=Badge(isLabelVisible:unread>0,label:Text('$unread'),child:const Icon(Icons.notifications_none_rounded,size:20)); if(widget.sidebar){return ListTile(dense:true,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),leading:bell,title:const Text('Notifications',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600)),onTap:open);} return IconButton(tooltip:error??'Notifications',onPressed:open,icon:bell); }
}
