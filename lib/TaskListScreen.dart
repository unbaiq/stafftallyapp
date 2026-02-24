import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

import 'CreateActivityScreen.dart';

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {

  final AudioPlayer _audioPlayer = AudioPlayer();

  List tasks = [];
  bool isLoading = true;
  bool isUpdating = false;
  int? playingId;

  String baseUrl = "https://stafftally.com/api"; // change if needed

  @override
  void initState() {
    super.initState();
    fetchTasks();
  }

  /* ================= FETCH ================= */

  Future<void> fetchTasks() async {
    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      final response = await http.get(
        Uri.parse("$baseUrl/activities"),
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json"
        },
      );

      if (response.statusCode == 200) {

        final decoded = jsonDecode(response.body);

        if (decoded["success"] == true) {

          // SUPPORT BOTH PAGINATED AND NORMAL RESPONSE

          if (decoded["data"] is List) {
            tasks = decoded["data"];
          }
          else if (decoded["data"]["data"] != null) {
            tasks = decoded["data"]["data"];
          }
        }
      }

    } catch (e) {
      print("TASK ERROR: $e");
    }

    setState(() => isLoading = false);
  }

  /* ================= UPDATE ================= */

  Future updateTask(int id, String status, String remark) async {

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    await http.put(
      Uri.parse("$baseUrl/activities/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json"
      },
      body: jsonEncode({
        "status": status,
        "remark": remark
      }),
    );
  }

  /* ================= COMPLETE ================= */

  Future completeTask(int id) async {

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    await http.post(
      Uri.parse("$baseUrl/activities/$id/complete"),
      headers: {
        "Authorization": "Bearer $token",
        "Accept": "application/json"
      },
    );
  }

  /* ================= DELETE ================= */

  Future deleteTask(int id) async {

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    await http.delete(
      Uri.parse("$baseUrl/activities/$id"),
      headers: {
        "Authorization": "Bearer $token"
      },
    );
  }

  /* ================= HELPERS ================= */

  bool isOverdue(task) {

    if (task["status"] == "completed") return false;

    DateTime due = DateTime.parse(task["due_date"]);

    return due.isBefore(DateTime.now());
  }

  Color statusColor(String status) {

    switch (status) {
      case "completed":
        return Colors.green;
      case "hold":
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  /* ================= UI ================= */

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: const Color(0xffF4F6FA),

      appBar: AppBar(
        elevation: 0,
        centerTitle: false,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              "Tasks",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              "Manage your activities",
              style: TextStyle(
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: [

          /// ADD TASK
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: "Create Task",
            onPressed: () async {

              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>  CreateActivityScreen(),
                ),
              );

              fetchTasks(); // refresh after creating
            },
          ),

          /// REFRESH
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: fetchTasks,
          ),

          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: fetchTasks,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: isLoading || isUpdating
              ? shimmer()
              : tasks.isEmpty
              ? const Center(child: Text("No Tasks"))
              : ListView.builder(
            itemCount: tasks.length,
            itemBuilder: (_, i) => taskCard(tasks[i]),
          ),
        ),
      ),
    );
  }

  /* ================= CARD ================= */

  Widget taskCard(task) {

    Color left = statusColor(task["status"]);

    if (isOverdue(task)) {
      left = Colors.red;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [

          Container(
            width: 5,
            height: 120,
            decoration: BoxDecoration(
              color: left,
              borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(12)),
            ),
          ),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          task["activity_name"],
                          style: const TextStyle(
                              fontWeight: FontWeight.bold),
                        ),
                      ),

                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        onPressed: () => showEditDialog(task["id"]),
                      ),

                      IconButton(
                        icon: const Icon(Icons.delete, size: 18),
                        onPressed: () async {
                          await deleteTask(task["id"]);
                          fetchTasks();
                        },
                      )
                    ],
                  ),

                  Text(task["description"] ?? ""),

                  const SizedBox(height: 8),

                  Row(
                    children: [

                      Text(
                        DateFormat("dd MMM")
                            .format(DateTime.parse(task["start_date"])),
                        style: const TextStyle(fontSize: 12),
                      ),

                      const SizedBox(width: 10),

                      Text(
                        DateFormat("dd MMM")
                            .format(DateTime.parse(task["due_date"])),
                        style: const TextStyle(fontSize: 12),
                      ),

                      if (isOverdue(task))
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Text(
                            "OVERDUE",
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold),
                          ),
                        )
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [

                      if (task["image"] != null)
                        IconButton(
                          icon: const Icon(Icons.image),
                          onPressed: () => showImage(task["image"]),
                        ),

                      if (task["voice"] != null)
                        IconButton(
                          icon: Icon(
                            playingId == task["id"]
                                ? Icons.stop
                                : Icons.play_arrow,
                          ),
                          onPressed: () => playVoice(task),
                        ),

                      const Spacer(),

                      if (task["status"] != "completed")
                        IconButton(
                          icon: const Icon(Icons.check_circle,
                              color: Colors.green),
                          onPressed: () async {
                            await completeTask(task["id"]);
                            fetchTasks();
                          },
                        ),

                      statusBadge(task["status"])
                    ],
                  )
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  /* ================= BADGE ================= */

  Widget statusBadge(String status) {

    Color c = statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withOpacity(.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: c),
      ),
    );
  }

  /* ================= IMAGE ================= */

  void showImage(String path) {

    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: Image.network(
          "https://stafftally.com/storage/$path",
        ),
      ),
    );
  }

  /* ================= VOICE ================= */

  void playVoice(task) async {

    if (playingId == task["id"]) {
      await _audioPlayer.stop();
      setState(() => playingId = null);
    } else {

      await _audioPlayer.stop();

      await _audioPlayer.play(
        UrlSource("https://stafftally.com/storage/${task["voice"]}"),
      );

      setState(() => playingId = task["id"]);
    }
  }

  /* ================= EDIT ================= */

  void showEditDialog(int id) {

    String status = "pending";
    final remark = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Update Task"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            DropdownButtonFormField(
              value: status,
              items: const [
                DropdownMenuItem(value: "pending", child: Text("Pending")),
                DropdownMenuItem(value: "hold", child: Text("Hold")),
                DropdownMenuItem(value: "completed", child: Text("Completed")),
              ],
              onChanged: (v) => status = v!,
            ),

            TextField(
              controller: remark,
              decoration: const InputDecoration(labelText: "Remark"),
            )
          ],
        ),
        actions: [

          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),

          ElevatedButton(
              onPressed: () async {

                Navigator.pop(context);

                setState(() => isUpdating = true);

                await updateTask(id, status, remark.text);

                await fetchTasks();

                setState(() => isUpdating = false);
              },
              child: const Text("Save"))
        ],
      ),
    );
  }

  /* ================= SHIMMER ================= */

  Widget shimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: ListView.builder(
        itemCount: 6,
        itemBuilder: (_, __) => Container(
          height: 120,
          margin: const EdgeInsets.only(bottom: 12),
          color: Colors.white,
        ),
      ),
    );
  }
}

