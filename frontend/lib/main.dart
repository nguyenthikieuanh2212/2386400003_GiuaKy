import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const navy = Color(0xFF173F86);
const ink = Color(0xFF14264A);
const pale = Color(0xFFF3F6FC);
const apiOverride = String.fromEnvironment('API_BASE');
String get apiBase => apiOverride.isNotEmpty
    ? apiOverride
    : (kIsWeb ? 'http://127.0.0.1:8000/api/v1' : 'http://10.0.3.2:8000/api/v1');

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TOEIC Reading',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: navy),
      scaffoldBackgroundColor: pale,
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: ink),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: navy, foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      )),
    ),
    home: const StudentHome(),
  );
}

typedef Json = Map<String, dynamic>;
List<Json> records(dynamic data) => (data as List).map((e) => Map<String,dynamic>.from(e as Map)).toList();
int integer(dynamic value) => (value as num).toInt();

Future<dynamic> request(String path, {Json? body, bool post = false}) async {
  final uri = Uri.parse('$apiBase$path');
  final r = await (post
      ? http.post(uri, headers: {'Content-Type':'application/json'}, body: jsonEncode(body ?? {}))
      : http.get(uri)).timeout(const Duration(seconds: 45));
  final data = jsonDecode(utf8.decode(r.bodyBytes));
  if (r.statusCode < 200 || r.statusCode >= 300) {
    throw Exception(data is Map ? data['detail'] ?? 'Lỗi máy chủ' : 'Lỗi máy chủ');
  }
  return data;
}

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});
  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  List<Json> exams = [];
  List<Json> questions = [];
  List<Json> groups = [];
  Json? exam;
  Json? result;
  int? attemptId;
  int page = 0;
  int index = 0;
  int seconds = 0;
  DateTime? deadline;
  Timer? ticker;
  bool busy = false;
  bool review = false;
  String? error;
  Map<String,String> answers = {};
  @override
  void initState() { super.initState(); loadExams(); }
  @override
  void dispose() { ticker?.cancel(); super.dispose(); }

  Future<void> loadExams() async {
    setState(() { busy = true; error = null; });
    try {
      final data = await request('/student/exams');
      if (mounted) setState(() { exams = records(data); });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> start(Json selected) async {
    setState(() { busy = true; error = null; });
    try {
      final data = await request('/student/exams/${selected['id']}/start', post: true) as Map;
      if (!mounted) return;
      setState(() {
        exam = Map<String,dynamic>.from(data['exam'] as Map);
        questions = records(exam!['questions']);
        groups = records(exam!['groups']);
        attemptId = integer(data['attempt_id']);
        seconds = integer(data['remaining_seconds']);
        deadline = DateTime.now().add(Duration(seconds: seconds));
        answers = {}; index = 0; page = 1; result = null; review = false;
      });
      ticker?.cancel();
      ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || page != 1) return;
        final remaining = deadline!.difference(DateTime.now()).inSeconds;
        setState(() { seconds = remaining > 0 ? remaining : 0; });
        if (seconds == 0 && !busy) { ticker?.cancel(); submit(); }
      });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> submit() async {
    if (busy || attemptId == null) return;
    setState(() { busy = true; error = null; });
    try {
      final data = await request('/student/attempts/$attemptId/submit', post: true, body: {'answers': answers});
      if (!mounted) return;
      ticker?.cancel();
      setState(() { result = Map<String,dynamic>.from(data as Map); page = 2; review = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); });
    } finally {
      if (mounted) setState(() { busy = false; });
    }
  }

  Future<void> confirmSubmit() async {
    if (busy) return;
    final skipped = questions.length - answers.length;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Xác nhận nộp bài'),
      content: Text(skipped > 0 ? 'Bạn còn $skipped câu chưa trả lời. Bạn có chắc chắn muốn nộp bài?' : 'Bạn đã trả lời tất cả câu hỏi. Nộp bài ngay?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context,false), child: const Text('Tiếp tục làm')),
        FilledButton(onPressed: () => Navigator.pop(context,true), child: const Text('Nộp bài')),
      ],
    ));
    if (confirmed == true) await submit();
  }

  void goHome() {
    ticker?.cancel();
    setState(() { page = 0; error = null; review = false; });
    loadExams();
  }

  String get clock => '${(seconds ~/ 60).toString().padLeft(2,'0')}:${(seconds % 60).toString().padLeft(2,'0')}';
  Widget card(Widget child, {EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
    padding: padding,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE1E6EF)),
      boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2))]),
    child: child,
  );
  Widget heading(String text) => Text(text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink));
  Widget fullButton(String label, VoidCallback? onPressed, {IconData? icon}) => SizedBox(
    width: double.infinity,
    child: FilledButton(onPressed: onPressed, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      if (icon != null) ...[Icon(icon,size: 18), const SizedBox(width: 8)], Text(label,style: const TextStyle(fontWeight: FontWeight.w700)),
    ])),
  );
  Widget errorBox() => error == null ? const SizedBox.shrink() : Container(
    width: double.infinity, padding: const EdgeInsets.all(12), margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(color: const Color(0xFFFFE8E7),borderRadius: BorderRadius.circular(8)),
    child: Text(error!,style: const TextStyle(color: Color(0xFFA12525))),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: Text(page == 0 ? 'TOEIC Reading' : page == 1 ? 'Làm bài thi' : 'Kết quả bài thi',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      leading: page == 2 ? IconButton(onPressed: goHome,icon:const Icon(Icons.arrow_back)) : const Icon(Icons.menu_book_rounded,color:navy),
      actions: [
        if (page == 0) IconButton(onPressed: busy ? null : loadExams, icon:const Icon(Icons.refresh)),
        if (page == 1) TextButton(onPressed: busy ? null : confirmSubmit,child: const Text('Nộp bài',style: TextStyle(fontWeight: FontWeight.w700))),
      ],
    ),
    body: SafeArea(child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720),
        child: page == 0 ? examList() : page == 1 ? examScreen() : resultScreen()),
    )),
  );

  Widget examList() => RefreshIndicator(onRefresh: loadExams, child: ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(16),
    children: [
      heading('Danh sách đề thi'),
      const SizedBox(height: 4),
      const Text('Chọn đề thi để luyện tập kỹ năng TOEIC Reading.',style: TextStyle(color:Color(0xFF536782))),
      const SizedBox(height: 16),
      errorBox(),
      if (busy) const LinearProgressIndicator(),
      if (!busy && exams.isEmpty) card(const Column(children: [
        Icon(Icons.inbox_outlined, size: 42, color: navy),
        SizedBox(height: 8), Text('Chưa có đề thi đang mở',style: TextStyle(fontWeight: FontWeight.bold)),
        Text('Vui lòng chờ giảng viên xuất bản đề thi.',textAlign:TextAlign.center),
      ])),
      ...exams.map((e) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: card(Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start,children: [
            Container(width: 48,height: 48, decoration: BoxDecoration(color:const Color(0xFFE9EDFA),borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.menu_book_outlined,color:navy)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
              Text('${e['title']}',style: const TextStyle(fontSize:17,fontWeight:FontWeight.w800,color:ink)),
              const SizedBox(height:4),const Text('Luyện tập ngữ pháp, từ vựng và kỹ năng đọc hiểu.',style:TextStyle(color:Color(0xFF536782))),
              const SizedBox(height:8),
              Wrap(spacing: 12,runSpacing: 5,children: [
                Text('▤  ${e['question_count']} câu hỏi'),Text('◷  ${e['duration']} phút'),
              ]),
            ])),
          ]),
          const SizedBox(height: 14),
          fullButton('Bắt đầu thi  →',busy ? null : () => start(e)),
        ])),
      )),
      const SizedBox(height: 4),
      card(const Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Icon(Icons.info_outline,color:navy),SizedBox(width:10),
        Expanded(child:Text('Lưu ý: đồng hồ bắt đầu đếm ngược ngay khi bạn bắt đầu thi. Bài thi tự động nộp khi hết thời gian.',style:TextStyle(color:navy))),
      ])),
    ],
  ));

  Widget readingBlock(Json block) {
    if (block['type'] != 'image') return Padding(padding:const EdgeInsets.only(bottom:8),child:Text('${block['content']}',style:const TextStyle(height:1.5)));
    try {
      final raw = block['content'].toString();
      final Uint8List bytes = base64Decode(raw.contains(',') ? raw.split(',').last : raw);
      return Column(children:[
        GestureDetector(onTap: () => showDialog<void>(context:context,builder: (context) => Dialog(
          insetPadding: const EdgeInsets.all(8),
          child: Column(mainAxisSize:MainAxisSize.min,children:[
            Align(alignment:Alignment.centerRight,child:IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))),
            Flexible(child: InteractiveViewer(maxScale:5,child:Image.memory(bytes,fit:BoxFit.contain))),
          ]),
        )), child:Image.memory(bytes,fit:BoxFit.contain, width:double.infinity, errorBuilder:(_,__,___)=>const Text('Không đọc được ảnh bài đọc'))),
        const Text('Chạm ảnh để phóng to',style:TextStyle(color:Colors.grey,fontSize:11)),
        const SizedBox(height:8),
      ]);
    } catch (_) {
      return const Text('Không đọc được ảnh bài đọc.');
    }
  }

  Future<void> jumpTo() async {
    final selected = await showModalBottomSheet<int>(context: context, isScrollControlled:true,builder:(context)=>SafeArea(
      child: SizedBox(height:MediaQuery.of(context).size.height*0.65,child:Padding(
        padding:const EdgeInsets.all(16),child:Column(children:[
          const Text('Danh sách câu hỏi',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
          const SizedBox(height:8),Text('Đã trả lời ${answers.length}/${questions.length} câu'),
          const SizedBox(height:12),
          Expanded(child:GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:5, mainAxisSpacing:8,crossAxisSpacing:8),itemCount:questions.length,itemBuilder:(context,i){
            final done = answers.containsKey(questions[i]['id'].toString());
            return OutlinedButton(style:OutlinedButton.styleFrom(backgroundColor:done?const Color(0xFFDDE8FD):Colors.white,padding:EdgeInsets.zero),onPressed:()=>Navigator.pop(context,i),child:Text('${questions[i]['number']}'));
          })),
        ]),
      )),
    ));
    if (selected != null && mounted) setState(() { index = selected; });
  }

  Widget examScreen() {
    if (questions.isEmpty) return const Center(child:Text('Không có câu hỏi.'));
    final q = questions[index];
    final id = q['id'].toString();
    final options=records(q['options']);
    final currentGroups=groups.where((g)=>g['id']==q['group_id']);
    final group = currentGroups.isEmpty ? null : currentGroups.first;
    return Column(children:[
      Container(color:Colors.white,padding:const EdgeInsets.fromLTRB(16,10,16,12),child:Column(children:[
        Row(children:[
          Expanded(child:Text('${answers.length}/${questions.length} câu đã trả lời',style:const TextStyle(fontWeight:FontWeight.w700,color:ink))),
          Icon(Icons.timer_outlined,color:seconds<300?Colors.red:navy),const SizedBox(width:5),
          Text(clock,style:TextStyle(color:seconds<300?Colors.red:navy,fontSize:20,fontWeight:FontWeight.w800)),
        ]),
        const SizedBox(height:9),
        LinearProgressIndicator(value:answers.length/questions.length,minHeight:6,borderRadius:BorderRadius.circular(6),color:navy,backgroundColor:const Color(0xFFE1E7F1)),
      ])),
      if(busy) const LinearProgressIndicator(),
      Expanded(child:ListView(key:ValueKey(index),padding:const EdgeInsets.all(14),children:[
        errorBox(),
        Row(children:[
          Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),decoration:BoxDecoration(color:const Color(0xFFE6EDFC),borderRadius:BorderRadius.circular(20)),child:Text('PART ${q['part']}',style:const TextStyle(color:navy,fontWeight:FontWeight.bold))),
          const Spacer(),TextButton.icon(onPressed:jumpTo,icon:const Icon(Icons.grid_view,size:18),label:Text('${index+1}/${questions.length}')),
        ]),
        if(group!=null) ...[
          card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Bài đọc ${group['label']}',style:const TextStyle(fontWeight:FontWeight.bold,color:ink)),
            const SizedBox(height:10),...records(group['reading']).map(readingBlock),
          ])),const SizedBox(height:12),
        ],
        card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Câu ${q['number']}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:ink)),
          const SizedBox(height:10),
          Text(q['text'].toString().trim().isEmpty?'Chọn đáp án phù hợp với chỗ trống trong bài đọc.':'${q['text']}',style:const TextStyle(fontSize:16,height:1.5)),
          const SizedBox(height:14),
          ...List.generate(options.length,(i){
            final o=options[i]; final key=o['key'].toString(); final chosen=answers[id]==key;
            return Padding(padding:const EdgeInsets.only(bottom:9),child:Material(
              color:chosen?const Color(0xFFE7EFFF):Colors.white,borderRadius:BorderRadius.circular(9),
              child:InkWell(borderRadius:BorderRadius.circular(9),onTap:busy||seconds==0?null:()=>setState((){if(chosen){answers.remove(id);}else{answers[id]=key;}}),
                child:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(border:Border.all(color:chosen?navy:const Color(0xFFDBE2EE)),borderRadius:BorderRadius.circular(9)),child:Row(children:[
                  CircleAvatar(radius:15,backgroundColor:chosen?navy:const Color(0xFFEFF2F8),foregroundColor:chosen?Colors.white:ink,child:Text(String.fromCharCode(65+i))),
                  const SizedBox(width:10),Expanded(child:Text('${o['text']}',style:const TextStyle(fontSize:15))),
                  if(chosen)const Icon(Icons.check_circle,color:navy,size:19),
                ])),
              ),
            ));
          }),
          if(answers.containsKey(id)) TextButton(onPressed:busy||seconds==0?null:()=>setState(()=>answers.remove(id)),child:const Text('Bỏ chọn đáp án')),
        ])),
      ])),
      Container(color:Colors.white,padding:const EdgeInsets.all(12),child:Row(children:[
        Expanded(child:OutlinedButton(onPressed:index==0||busy?null:()=>setState(()=>index--),child:const Text('← Câu trước'))),
        const SizedBox(width:8),
        Expanded(child:FilledButton(onPressed:busy?null:index==questions.length-1?confirmSubmit:()=>setState(()=>index++),child:Text(index==questions.length-1?'Nộp bài':'Câu tiếp →'))),
      ])),
    ]);
  }

  Widget resultScreen() {
    final r=result!;
    final details=records(r['details']);
    return ListView(padding:const EdgeInsets.all(16),children:[
      card(Column(children:[
        const CircleAvatar(radius:32,backgroundColor:Color(0xFFE4EEFF),child:Icon(Icons.emoji_events_outlined,size:36,color:navy)),
        const SizedBox(height:10),heading('Hoàn thành bài thi!'),
        const SizedBox(height:6),Text('${exam?['title']}',textAlign:TextAlign.center),
        const SizedBox(height:16),
        Text('${r['score']}/${r['total']}',style:const TextStyle(fontSize:40,fontWeight:FontWeight.w900,color:navy)),
        const Text('Điểm luyện tập',style:TextStyle(color:Colors.grey)),
        const SizedBox(height:18),
        Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
          scoreCell('Đúng',r['correct_count'],Colors.green),
          scoreCell('Sai',r['wrong_count'],Colors.red),
          scoreCell('Bỏ qua',r['skipped_count'],Colors.orange),
        ]),
      ])),
      const SizedBox(height:14),
      fullButton(review?'Ẩn đáp án':'Xem lại đáp án',()=>setState(()=>review=!review),icon:Icons.fact_check_outlined),
      const SizedBox(height:8),
      OutlinedButton(onPressed:goHome,child:const Text('Về danh sách đề thi')),
      if(review) ...details.map((d){
        final qOptions=records(d['options']);
        final selected=d['selected'];final correct=d['correct'];
        String displayKey(dynamic key){
          final i=qOptions.indexWhere((x)=>x['key']==key);
          return i>=0?String.fromCharCode(65+i):'—';
        }
        return Padding(padding:const EdgeInsets.only(top:10),child:card(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text('Câu ${d['number']} · Part ${d['part']}',style:const TextStyle(fontWeight:FontWeight.w800,color:ink))),
            Text(selected==null?'Bỏ qua':d['is_correct']==true?'Đúng':'Sai',style:TextStyle(color:selected==null?Colors.orange:d['is_correct']==true?Colors.green:Colors.red,fontWeight:FontWeight.bold)),
          ]),
          if(d['text'].toString().isNotEmpty) Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text('${d['text']}')),
          ...List.generate(qOptions.length,(i){final option=qOptions[i];final isCorrect=option['key']==correct;final isSelected=option['key']==selected;return Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Text('${String.fromCharCode(65+i)}. ${option['text']}${isCorrect?'  ✓':''}${isSelected?'  (Đã chọn)':''}',style:TextStyle(color:isCorrect?Colors.green.shade800:isSelected?Colors.red:ink)));}),
          const Divider(),
          Text('Bạn chọn: ${displayKey(selected)}  |  Đáp án đúng: ${displayKey(correct)}'),
          if(d['hint'].toString().isNotEmpty)Text('Gợi ý: ${d['hint']}',style:const TextStyle(color:Color(0xFF536782))),
        ])));
      }),
    ]);
  }
  Widget scoreCell(String name,dynamic value,Color color)=>Column(children:[Text('$value',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold,color:color)),Text(name)]);
}
