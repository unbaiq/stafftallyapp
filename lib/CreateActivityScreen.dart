import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CreateActivityScreen extends StatefulWidget {
  const CreateActivityScreen({super.key});

  @override
  State<CreateActivityScreen> createState() => _CreateActivityScreenState();
}

class _CreateActivityScreenState extends State<CreateActivityScreen> {

  final _formKey = GlobalKey<FormState>();

  final activityName = TextEditingController();
  final description = TextEditingController();
  final startDate = TextEditingController();
  final dueDate = TextEditingController();

  bool loading = false;

  File? imageFile;
  final picker = ImagePicker();

  final recorder = AudioRecorder();
  final player = AudioPlayer();

  bool recording = false;
  String? audioPath;
  int seconds = 0;
  Timer? timer;

  @override
  void dispose() {

    timer?.cancel();

    if (recording) {
      recorder.stop();
    }

    recorder.dispose();
    player.dispose();

    super.dispose();
  }

  /// DATE PICKER
  Future pickDate(TextEditingController controller) async {

    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime(2100),
    );

    if (date != null) {

      controller.text =
      "${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}";
    }
  }

  /// IMAGE PICK
  Future pickImage() async {

    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {

      setState(() {
        imageFile = File(picked.path);
      });
    }
  }

  /// AUDIO RECORD
  Future toggleRecording() async {

    if (recording) {

      audioPath = await recorder.stop();

      timer?.cancel();

      setState(() {
        recording = false;
      });

    } else {

      if (await recorder.hasPermission()) {

        final dir = await getTemporaryDirectory();

        final path =
            "${dir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a";

        await recorder.start(
          const RecordConfig(),
          path: path,
        );

        seconds = 0;

        timer = Timer.periodic(const Duration(seconds: 1), (_) {
          setState(() {
            seconds++;
          });
        });

        setState(() {
          recording = true;
          audioPath = path;
        });
      }
    }
  }

  Future playAudio() async {

    if (audioPath != null) {
      await player.play(DeviceFileSource(audioPath!));
    }
  }

  Future createActivity() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => loading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      if (token == null) {
        error("Login expired. Please login again.");
        setState(() => loading = false);
        return;
      }

      var request = http.MultipartRequest(
        "POST",
        Uri.parse("https://stafftally.com/api/activities"),
      );

      request.headers.addAll({
        "Authorization": "Bearer $token",
        "Accept": "application/json",
      });

      request.fields["activity_name"] = activityName.text.trim();
      request.fields["description"] = description.text.trim();
      request.fields["start_date"] = startDate.text;
      request.fields["due_date"] = dueDate.text;

      /// MUST EXIST IN DATABASE
      request.fields["company_id"] = "1";
      request.fields["staff_id"] = "1";

      /// IMAGE
      if (imageFile != null && await imageFile!.exists()) {
        request.files.add(
          await http.MultipartFile.fromPath(
            "image",
            imageFile!.path,
          ),
        );
      }

      /// VOICE
      if (audioPath != null && File(audioPath!).existsSync()) {
        request.files.add(
          await http.MultipartFile.fromPath(
            "voice",
            audioPath!,
          ),
        );
      }

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      print("STATUS: ${response.statusCode}");
      print("BODY: $responseBody");

      setState(() => loading = false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(responseBody);

        if (decoded["success"] == true) {
          success("Activity Created");
          Navigator.pop(context);
          return;
        }
      }

      error(responseBody);
    } catch (e) {
      setState(() => loading = false);
      error(e.toString());
    }
  }
  void success(String msg) {

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.green,
      ),
    );
  }

  void error(String msg) {

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red,
      ),
    );
  }

  /// UI
  @override
  Widget build(BuildContext context) {

    return Scaffold(

      backgroundColor: const Color(0xffF5F7FB),

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          "Create Task",
          style: TextStyle(color: Colors.black),
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [

              section(
                "Activity Info",
                Column(
                  children: [

                    input("Activity Name", activityName, required: true),

                    const SizedBox(height: 12),

                    input("Description", description, maxLines: 3),
                  ],
                ),
              ),

              section(
                "Schedule",
                Row(
                  children: [

                    Expanded(
                        child: dateField("Start Date", startDate)),

                    const SizedBox(width: 10),

                    Expanded(
                        child: dateField("Due Date", dueDate)),
                  ],
                ),
              ),

              section(
                "Attachments",
                Column(
                  children: [

                    uploadTile(
                      icon: Icons.image,
                      label: imageFile == null
                          ? "Upload Image"
                          : "Change Image",
                      onTap: pickImage,
                    ),

                    const SizedBox(height: 10),

                    uploadTile(
                      icon: recording
                          ? Icons.stop
                          : Icons.mic,
                      label: recording
                          ? "Recording ${seconds}s"
                          : "Record Voice",
                      onTap: toggleRecording,
                      trailing: audioPath != null
                          ? IconButton(
                        icon: const Icon(Icons.play_arrow),
                        onPressed: playAudio,
                      )
                          : null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: loading ? null : createActivity,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff2563EB),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: loading
                      ? const CircularProgressIndicator(
                      color: Colors.white)
                      : const Text(
                    "Create Activity",
                    style: TextStyle(fontSize: 16,color: Colors.white),
                  ),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  /// UI Components

  Widget section(String title, Widget child) {

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(.05),
              blurRadius: 10)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          Text(
            title,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          child
        ],
      ),
    );
  }

  Widget input(String label, TextEditingController controller,
      {bool required = false, int maxLines = 1}) {

    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: (v) {
        if (required && (v == null || v.isEmpty)) {
          return "Required";
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xffF9FAFB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget dateField(String label, TextEditingController controller) {

    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: () => pickDate(controller),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.calendar_today),
        filled: true,
        fillColor: const Color(0xffF9FAFB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  Widget uploadTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Widget? trailing,
  }) {

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [

            Icon(icon),

            const SizedBox(width: 10),

            Expanded(child: Text(label)),

            if (trailing != null) trailing
          ],
        ),
      ),
    );
  }
}