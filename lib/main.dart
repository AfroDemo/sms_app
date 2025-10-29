import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';

// You must add these permissions to your android/app/src/main/AndroidManifest.xml
// <uses-permission android:name="android.permission.READ_SMS"/>
// <uses-permission android:name="android.permission.SEND_SMS"/>

void main() {
  runApp(const SmsApp());
}

class SmsApp extends StatelessWidget {
  const SmsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simple SMS App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const SmsHomePage(),
    );
  }
}

class SmsHomePage extends StatefulWidget {
  const SmsHomePage({super.key});

  @override
  State<SmsHomePage> createState() => _SmsHomePageState();
}

class _SmsHomePageState extends State<SmsHomePage> {
  // Instance of the telephony package
  final Telephony _telephony = Telephony.instance;

  // Controllers for the text fields
  final _phoneController = TextEditingController();
  final _msgController = TextEditingController();

  // State variables
  bool _permissionsGranted = false;
  List<SmsMessage> _messages = [];
  String _messageSendStatus = '';

  @override
  void initState() {
    super.initState();
    // Request permissions when the app starts
    _requestSmsPermission();
  }

  // --- Permission Handling ---

  Future<void> _requestSmsPermission() async {
    // Use permission_handler to request SMS permission
    var status = await Permission.sms.request();

    if (status.isGranted) {
      setState(() {
        _permissionsGranted = true;
      });
      // Once permissions are granted, load the inbox
      _readInbox();
    } else {
      setState(() {
        _permissionsGranted = false;
      });
      // Show a dialog or snackbar if permission is denied
      if (mounted) {
        _showPermissionDeniedDialog();
      }
    }
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Denied'),
        content: const Text(
            'This app needs SMS permissions to read and send messages. '
            'Please grant the permission in your phone settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            // Opens app settings so the user can grant permission
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  // --- SMS Functionality ---

  Future<void> _readInbox() async {
    if (!_permissionsGranted) {
      _showPermissionDeniedDialog();
      return;
    }

    try {
      // Get all SMS messages from the inbox
      List<SmsMessage> messages = await _telephony.getInboxSms(
        columns: [
          SmsColumn.ADDRESS, // Sender's phone number
          SmsColumn.BODY, // Message content
          SmsColumn.DATE_SENT, // Date message was sent
        ],
        // Sort by date received in descending order
        sortOrder: [
          OrderBy(SmsColumn.DATE_SENT, sort: Sort.DESC),
        ],
      );

      setState(() {
        _messages = messages;
      });
    } catch (e) {
      debugPrint("Error reading inbox: $e");
    }
  }

  Future<void> _sendSms() async {
    if (!_permissionsGranted) {
      _showPermissionDeniedDialog();
      return;
    }

    if (_phoneController.text.isEmpty || _msgController.text.isEmpty) {
      setState(() {
        _messageSendStatus = 'Please enter a phone number and message.';
      });
      return;
    }

    setState(() {
      _messageSendStatus = 'Sending...';
    });

    try {
      // Set up a listener to track the send status
      _telephony.sendSms(
        to: _phoneController.text,
        message: _msgController.text,
        statusListener: (SendStatus status) {
          // Handle the status
          setState(() {
            if (status == SendStatus.SENT) {
              _messageSendStatus = 'Message Sent';
              _msgController.clear(); // Clear message field on success
            } else if (status == SendStatus.DELIVERED) {
              _messageSendStatus = 'Message Delivered';
            }
          });
        },
      );
    } catch (e) {
      setState(() {
        _messageSendStatus = "Error sending: $e";
      });
      debugPrint("Error sending SMS: $e");
    }
  }

  // --- UI Build ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Simple SMS App'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Send SMS Section ---
            const Text('Send New Message',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _msgController,
              decoration: const InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _permissionsGranted ? _sendSms : _requestSmsPermission,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child:
                  Text(_permissionsGranted ? 'Send SMS' : 'Grant Permissions'),
            ),
            const SizedBox(height: 12),
            if (_messageSendStatus.isNotEmpty)
              Text(_messageSendStatus, textAlign: TextAlign.center),

            const Divider(height: 40),

            // --- Read Inbox Section ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Inbox Messages',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _readInbox,
                  tooltip: 'Refresh Inbox',
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_permissionsGranted)
              const Center(
                  child: Text('SMS permission is required to read inbox.')),

            // --- Message List ---
            Expanded(
              child: _messages.isEmpty
                  ? const Center(child: Text('Inbox is empty or loading...'))
                  : ListView.builder(
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        final sentDate = msg.dateSent != null
                            ? DateTime.fromMillisecondsSinceEpoch(msg.dateSent!)
                            : null;

                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            leading:
                                const CircleAvatar(child: Icon(Icons.person)),
                            title: Text(
                              msg.address ?? 'Unknown Sender',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(msg.body ?? '[No Content]'),
                            trailing: Text(
                              sentDate != null
                                  ? '${sentDate.hour}:${sentDate.minute.toString().padLeft(2, '0')}'
                                  : '',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Clean up the controllers when the widget is disposed.
    _phoneController.dispose();
    _msgController.dispose();
    super.dispose();
  }
}
