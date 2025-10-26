// My Event Planner - main.dart
// A single-file Flutter example implementing features requested by the user.
// Note: this is a fairly complete example but some plugin setup (Android/iOS
// permissions, camera initialization) may need platform configuration.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:camera/camera.dart';
import 'package:path/path.dart' as p;

// ------------------------------------------------------------------
// Model class
// ------------------------------------------------------------------
class EventItem {
  String id;
  String title;
  String description;
  String category;
  DateTime date;
  TimeOfDay time;
  String? photoPath; // local file
  String? videoUrl; // optional

  EventItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.date,
    required this.time,
    this.photoPath,
    this.videoUrl,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'date': date.toIso8601String(),
        'time': '${time.hour}:${time.minute}',
        'photoPath': photoPath,
        'videoUrl': videoUrl,
      };

  factory EventItem.fromJson(Map<String, dynamic> j) {
    final parts = (j['time'] as String).split(':');
    return EventItem(
      id: j['id'],
      title: j['title'],
      description: j['description'],
      category: j['category'],
      date: DateTime.parse(j['date']),
      time: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
      photoPath: j['photoPath'],
      videoUrl: j['videoUrl'],
    );
  }
}

// ------------------------------------------------------------------
// Main App
// ------------------------------------------------------------------
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Camera plugin requires available cameras; capturing a list here.
  List<CameraDescription> cameras = [];
  try {
    cameras = await availableCameras();
  } catch (e) {
    // ignore: avoid_print
    print('No cameras found or camera plugin failed: $e');
  }

  runApp(MyApp(availableCameras: cameras));
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> availableCameras;
  const MyApp({Key? key, required this.availableCameras}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Event Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: HomeScreen(cameras: availableCameras),
    );
  }
}

// ------------------------------------------------------------------
// HomeScreen with TabController
// ------------------------------------------------------------------
class HomeScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  const HomeScreen({Key? key, required this.cameras}) : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  List<EventItem> events = [];
  late File storageFile;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _initStorage();
  }

  Future<void> _initStorage() async {
    final dir = await getApplicationDocumentsDirectory();
    storageFile = File(p.join(dir.path, 'events.json'));
    if (await storageFile.exists()) {
      try {
        final text = await storageFile.readAsString();
        final List<dynamic> arr = json.decode(text);
        events = arr.map((e) => EventItem.fromJson(e)).toList();
      } catch (e) {
        // ignore: avoid_print
        print('Failed loading events: $e');
      }
    }
    setState(() {
      loaded = true;
    });
  }

  Future<void> _saveToDisk() async {
    final arr = events.map((e) => e.toJson()).toList();
    await storageFile.writeAsString(json.encode(arr));
  }

  void _addOrUpdateEvent(EventItem item, {bool isUpdate = false}) async {
    if (isUpdate) {
      final index = events.indexWhere((e) => e.id == item.id);
      if (index != -1) events[index] = item;
    } else {
      events.add(item);
    }
    await _saveToDisk();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isUpdate ? 'Event diperbarui' : 'Event ditambahkan'),
    ));
  }

  void _deleteEvent(String id) async {
    events.removeWhere((e) => e.id == id);
    await _saveToDisk();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Event Planner'),
          bottom: const TabBar(tabs: [Tab(text: 'Daftar Event'), Tab(text: 'Tambah Event'), Tab(text: 'Media')]),
        ),
        body: TabBarView(children: [
          // TAB 1: Daftar Event
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                children: [
                  // A sample Row with summary
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Total event: ${events.length}'),
                      ElevatedButton.icon(
                        onPressed: () async {
                          // simple animation example - trigger page with AnimatedSwitcher
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => EventCalendarScreen(events: events)));
                        },
                        icon: const Icon(Icons.calendar_today),
                        label: const Text('Lihat Kalender'),
                      )
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: loaded
                        ? ListView.builder(
                            itemCount: events.length,
                            itemBuilder: (context, index) {
                              final ev = events[index];
                              return Card(
                                child: ListTile(
                                  leading: ev.photoPath != null
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(6),
                                          child: Image.file(File(ev.photoPath!), width: 56, height: 56, fit: BoxFit.cover),
                                        )
                                      : const Icon(Icons.event),
                                  title: Text(ev.title),
                                  subtitle: Text('${ev.category} • ${ev.date.toLocal().toString().split(' ')[0]} ${ev.time.format(context)}'),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => EventDetailScreen(event: ev, onUpdate: _addOrUpdateEvent, onDelete: _deleteEvent, cameras: widget.cameras)),
                                    );
                                  },
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (v) async {
                                      if (v == 'edit') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => AddEditEventScreen(
                                              cameras: widget.cameras,
                                              existing: ev,
                                              onSave: _addOrUpdateEvent,
                                            ),
                                          ),
                                        );
                                      } else if (v == 'delete') {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (_) => AlertDialog(
                                            title: const Text('Konfirmasi'),
                                            content: const Text('Hapus event ini?'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
                                              ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
                                            ],
                                          ),
                                        );
                                        if (ok == true) {
                                          _deleteEvent(ev.id);
                                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Event dihapus')));
                                        }
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                      const PopupMenuItem(value: 'delete', child: Text('Hapus')),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )
                        : const Center(child: CircularProgressIndicator()),
                  ),
                ],
              ),
            ),
          ),

          // TAB 2: Tambah Event (form)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: AddEditEventScreen(cameras: widget.cameras, onSave: _addOrUpdateEvent),
            ),
          ),

          // TAB 3: Media (GridView + Video)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                children: [
                  const Text('Koleksi Media'),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 2,
                      childAspectRatio: 1,
                      children: events.map((e) {
                        return GestureDetector(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDetailScreen(event: e, onUpdate: _addOrUpdateEvent, onDelete: _deleteEvent, cameras: widget.cameras))),
                          child: Card(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (e.photoPath != null) Image.file(File(e.photoPath!), fit: BoxFit.cover)
                                else const Center(child: Icon(Icons.photo)),
                                Positioned(
                                  bottom: 8,
                                  left: 8,
                                  child: Container(
                                    color: Colors.black54,
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    child: Text(e.title, style: const TextStyle(color: Colors.white)),
                                  ),
                                )
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      // Demo video player page
                      Navigator.push(context, MaterialPageRoute(builder: (_) => VideoDemoScreen()));
                    },
                    icon: const Icon(Icons.play_circle_fill),
                    label: const Text('Play Demo Video'),
                  )
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------
// Add/Edit Event Screen (also used for adding new event)
// ------------------------------------------------------------------
class AddEditEventScreen extends StatefulWidget {
  final EventItem? existing;
  final Function(EventItem, {bool isUpdate}) onSave;
  final List<CameraDescription> cameras;
  const AddEditEventScreen({Key? key, required this.onSave, this.existing, required this.cameras}) : super(key: key);

  @override
  _AddEditEventScreenState createState() => _AddEditEventScreenState();
}

class _AddEditEventScreenState extends State<AddEditEventScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleC;
  late TextEditingController _descC;
  String category = 'Seminar';
  DateTime selectedDate = DateTime.now();
  TimeOfDay selectedTime = TimeOfDay.now();
  String? photoPath;
  String? videoUrl;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleC = TextEditingController(text: e?.title ?? '');
    _descC = TextEditingController(text: e?.description ?? '');
    category = e?.category ?? 'Seminar';
    selectedDate = e?.date ?? DateTime.now();
    selectedTime = e?.time ?? TimeOfDay.now();
    photoPath = e?.photoPath;
    videoUrl = e?.videoUrl;
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d != null) setState(() => selectedDate = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: selectedTime);
    if (t != null) setState(() => selectedTime = t);
  }

  Future<void> _takePhoto() async {
    if (widget.cameras.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Camera tidak tersedia')));
      return;
    }
    final camera = widget.cameras.first;
    final controller = CameraController(camera, ResolutionPreset.medium);
    await controller.initialize();

    // navigate to a simple camera preview
    final picturePath = await Navigator.push<String?>(context, MaterialPageRoute(builder: (_) => CameraCaptureScreen(controller: controller)));
    if (picturePath != null) setState(() => photoPath = picturePath);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final id = widget.existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
    final e = EventItem(
      id: id,
      title: _titleC.text.trim(),
      description: _descC.text.trim(),
      category: category,
      date: selectedDate,
      time: selectedTime,
      photoPath: photoPath,
      videoUrl: videoUrl,
    );
    widget.onSave(e, isUpdate: widget.existing != null);
    // after save show dialog
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sukses'),
        content: const Text('Data event tersimpan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _titleC,
              decoration: const InputDecoration(labelText: 'Judul Event'),
              validator: (v) => v == null || v.isEmpty ? 'Masukkan judul' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descC,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
              maxLines: 3,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Kategori: '),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: category,
                  items: ['Seminar', 'Ulang Tahun', 'Kampus', 'Lainnya'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => category = v ?? 'Seminar'),
                )
              ],
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Tanggal'),
                  TextButton(onPressed: _pickDate, child: Text('${selectedDate.toLocal().toString().split(' ')[0]}'))
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Waktu'),
                  TextButton(onPressed: _pickTime, child: Text(selectedTime.format(context)))
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton.icon(onPressed: _takePhoto, icon: const Icon(Icons.camera_alt), label: const Text('Ambil Foto')),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                    onPressed: () async {
                      // allow user to input video URL
                      final t = await showDialog<String>(
                        context: context,
                        builder: (_) => SimpleDialog(
                          title: const Text('Masukkan URL Video'),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: TextField(onSubmitted: (v) => Navigator.pop(context, v), decoration: const InputDecoration(hintText: 'https://...')),
                            )
                          ],
                        ),
                      );
                      if (t != null && t.isNotEmpty) setState(() => videoUrl = t);
                    },
                    icon: const Icon(Icons.video_library),
                    label: const Text('Tambahkan Video URL'))
              ],
            ),
            const SizedBox(height: 12),
            if (photoPath != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Preview Foto:'),
                  const SizedBox(height: 8),
                  Image.file(File(photoPath!), height: 150, fit: BoxFit.cover),
                ],
              ),
            const SizedBox(height: 12),
            Center(
              child: ElevatedButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Simpan')),
            )
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------
// Simple Camera Capture Screen
// ------------------------------------------------------------------
class CameraCaptureScreen extends StatefulWidget {
  final CameraController controller;
  const CameraCaptureScreen({Key? key, required this.controller}) : super(key: key);

  @override
  _CameraCaptureScreenState createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  bool taking = false;

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    if (taking) return;
    taking = true;
    try {
      final xfile = await widget.controller.takePicture();
      final dir = await getApplicationDocumentsDirectory();
      final filename = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final dest = File(p.join(dir.path, filename));
      await File(xfile.path).copy(dest.path);
      Navigator.pop(context, dest.path);
    } catch (e) {
      // ignore: avoid_print
      print('take picture failed: $e');
      Navigator.pop(context, null);
    } finally {
      taking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          CameraPreview(widget.controller),
          Positioned(
            bottom: 20,
            left: 0,
            right: 0,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FloatingActionButton(
                onPressed: _takePicture,
                child: const Icon(Icons.camera),
              )
            ]),
          )
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// Event Detail Screen
// ------------------------------------------------------------------
class EventDetailScreen extends StatefulWidget {
  final EventItem event;
  final List<CameraDescription> cameras;
  final Function(EventItem, {bool isUpdate}) onUpdate;
  final Function(String) onDelete;
  const EventDetailScreen({Key? key, required this.event, required this.onUpdate, required this.onDelete, required this.cameras}) : super(key: key);

  @override
  _EventDetailScreenState createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  VideoPlayerController? _videoController;

  @override
  void initState() {
    super.initState();
    if (widget.event.videoUrl != null && widget.event.videoUrl!.isNotEmpty) {
      _videoController = VideoPlayerController.network(widget.event.videoUrl!)
        ..initialize().then((_) {
          setState(() {});
        });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    return Scaffold(
      appBar: AppBar(
        title: Text(e.title),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AddEditEventScreen(cameras: widget.cameras, existing: e, onSave: widget.onUpdate)),
                );
              } else if (v == 'delete') {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Konfirmasi'),
                    content: const Text('Hapus event ini?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
                      ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
                    ],
                  ),
                );
                if (ok == true) {
                  widget.onDelete(e.id);
                  Navigator.pop(context);
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'delete', child: Text('Hapus')),
            ],
          )
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (e.photoPath != null) Image.file(File(e.photoPath!), height: 200, fit: BoxFit.cover),
              const SizedBox(height: 12),
              Text(e.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('${e.category} • ${e.date.toLocal().toString().split(' ')[0]} ${e.time.format(context)}'),
              const SizedBox(height: 12),
              Text(e.description),
              const SizedBox(height: 12),
              if (_videoController != null && _videoController!.value.isInitialized)
                AspectRatio(aspectRatio: _videoController!.value.aspectRatio, child: VideoPlayer(_videoController!))
              else if (e.videoUrl != null)
                Text('Video URL: ${e.videoUrl}'),
            ],
          ),
        ),
      ),
      floatingActionButton: _videoController != null
          ? FloatingActionButton(
              onPressed: () => setState(() {
                if (_videoController!.value.isPlaying) {
                  _videoController!.pause();
                } else {
                  _videoController!.play();
                }
              }),
              child: Icon(_videoController!.value.isPlaying ? Icons.pause : Icons.play_arrow),
            )
          : null,
    );
  }
}

// ------------------------------------------------------------------
// Simple calendar-like screen to demo AnimatedSwitcher transition
// ------------------------------------------------------------------
class EventCalendarScreen extends StatefulWidget {
  final List<EventItem> events;
  const EventCalendarScreen({Key? key, required this.events}) : super(key: key);

  @override
  _EventCalendarScreenState createState() => _EventCalendarScreenState();
}

class _EventCalendarScreenState extends State<EventCalendarScreen> {
  bool showList = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kalender (Demo)')),
      body: Center(
        child: Column(
          children: [
            ElevatedButton(onPressed: () => setState(() => showList = !showList), child: const Text('Toggle View')),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: showList
                    ? ListView(children: widget.events.map((e) => ListTile(title: Text(e.title))).toList())
                    : GridView.count(crossAxisCount: 3, children: widget.events.map((e) => Card(child: Center(child: Text(e.title)))).toList()),
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------
// Video demo screen
// ------------------------------------------------------------------
class VideoDemoScreen extends StatefulWidget {
  const VideoDemoScreen({Key? key}) : super(key: key);

  @override
  _VideoDemoScreenState createState() => _VideoDemoScreenState();
}

class _VideoDemoScreenState extends State<VideoDemoScreen> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    // replace with a valid sample URL or local asset (for local, add to pubspec assets)
    _controller = VideoPlayerController.network('https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4')
      ..initialize().then((_) => setState(() {}));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Demo Video')),
      body: Center(
        child: _controller == null
            ? const CircularProgressIndicator()
            : _controller!.value.isInitialized
                ? AspectRatio(aspectRatio: _controller!.value.aspectRatio, child: VideoPlayer(_controller!))
                : const CircularProgressIndicator(),
      ),
      floatingActionButton: _controller == null
          ? null
          : FloatingActionButton(
              onPressed: () {
                setState(() {
                  _controller!.value.isPlaying ? _controller!.pause() : _controller!.play();
                });
              },
              child: Icon(_controller!.value.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
    );
  }
}
