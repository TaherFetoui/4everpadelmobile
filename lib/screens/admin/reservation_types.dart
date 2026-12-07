import 'package:flutter/material.dart';
const reservationLabels = <String,String>{'match':'Match','championnat':'Championnat','cours':'Cours','entrainement':'Entraînement','location':'Location','equipe':'Match par équipe','tournoi':'Tournoi'};
const reservationColors = <String,Color>{'championnat':Color(0xfff2c434),'cours':Color(0xffffa7ab),'entrainement':Color(0xff3e86c1),'location':Color(0xff674fa7),'equipe':Color(0xff9fc5e9),'tournoi':Color(0xffb35d05)};
String reservationLabel(dynamic b)=>reservationLabels[b['reservation_type']]??'Match';
String reservationName(dynamic b)=> '${b['reservation_title']??''}'.trim().isEmpty?'${b['client_name']}':'${b['reservation_title']}';
int payerCount(dynamic b)=>int.tryParse('${b['players_count']}')??4;
