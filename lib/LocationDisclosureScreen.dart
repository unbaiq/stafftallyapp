import 'package:flutter/material.dart';

class LocationDisclosureScreen extends StatelessWidget {
  const LocationDisclosureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.location_on, size: 90, color: Colors.blue),
            SizedBox(height: 20),

            Text(
              "Location Access Required",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            SizedBox(height: 12),

            Text(
              "Staff Tally collects your location data in the background to:\n\n"
                  "• Mark accurate attendance\n"
                  "• Verify on-site presence\n"
                  "• Enable automatic check-in & check-out\n\n"
                  "Location may be collected even when the app is closed or not in use.\n\n"
                  "We do not share your location data with third parties.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Allow & Continue"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel"),
            ),
          ],
        ),
      ),
    );
  }
}
