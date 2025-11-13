import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_attendance/Auth/login_screen.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;
   CameraScreen({super.key, required this.camera});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController controller;
  late Future<void> initializeCamera;
  XFile? imageFile;
  String message = 'Ambil foto untuk Absensi.';
  
  bool _isProcessing = false;
  
  List<CameraDescription> _availableCameras = [];

  @override
  void initState() {
    super.initState();
    _initializeController(widget.camera);
    _fetchCameras();
  }

  Future<void> _fetchCameras() async {
    try {
      _availableCameras = await availableCameras();
    } catch (e) {
      print("Gagal mengambil daftar kamera: $e");
    }
  }

  void _initializeController(CameraDescription cameraDescription) {
    controller = CameraController(
      cameraDescription,
      ResolutionPreset.high,
      enableAudio: false,
    );
    initializeCamera = controller.initialize().then((_) {
      if (!mounted) {
        return;
      }
      setState(() {});
    }).catchError((e) {
      print("Gagal inisialisasi kamera: $e");
      setState(() {
        message = "Gagal inisialisasi kamera: $e";
      });
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _toggleCamera() async {
    if (_availableCameras.length > 1) {
      final currentCameraIndex = _availableCameras.indexWhere((c) => c.name == controller.description.name);
      final newCameraIndex = (currentCameraIndex + 1) % _availableCameras.length;
      final newCamera = _availableCameras[newCameraIndex];

      await controller.dispose();
      _initializeController(newCamera);
      
      setState(() {
        imageFile = null;
        message = 'Kamera diubah. Ambil foto untuk Absensi.';
      });
    } else {
      setState(() {
        message = 'Hanya ada satu kamera yang tersedia.';
      });
    }
  }

  Future<void> takePicture() async {
    if (!controller.value.isInitialized || _isProcessing) return; 

    setState(() {
      _isProcessing = true;
      message = "Mengambil gambar...";
    });

    try {
      final image = await controller.takePicture();

      final face = await detectFace(File(image.path));

      if (face.isNotEmpty) {
        setState(() {
          message = "✅ Wajah terdeteksi (${face.length}). Klik Lanjut Login.";
        });
      } else {
        setState(() {
          message = "❌ Wajah tidak terdeteksi. Coba lagi.";
        });
      }

      setState(() {
        imageFile = image;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        message = "gagal mengambil gambar: $e";
        _isProcessing = false;
      });
    }
  }

  Future<List<Face>> detectFace(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    final option = FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableLandmarks: true,
      enableClassification: true,
      enableContours: true,
    );

    final faceDetector = FaceDetector(options: option);

    final faces = await faceDetector.processImage(inputImage);
    await faceDetector.close();
    return faces;
  }
  
  Widget _buildCameraControls() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (_availableCameras.length > 1 && imageFile == null)
            FloatingActionButton(
              heroTag: 'toggleCamera',
              onPressed: _toggleCamera,
              backgroundColor: Colors.blueGrey,
              child: Icon(Icons.flip_camera_ios, color: Colors.white),
            ),
            
          FloatingActionButton(
            heroTag: 'takePicture',
            onPressed: _isProcessing ? null : takePicture,
            backgroundColor: _isProcessing ? Colors.grey : Colors.deepPurple,
            child: _isProcessing 
                ? CircularProgressIndicator(color: Colors.white) 
                : Icon(Icons.camera_alt, color: Colors.white),
          ),

          if (imageFile != null)
            FloatingActionButton(
              heroTag: 'resetPicture',
              onPressed: () {
                setState(() {
                  imageFile = null;
                  message = 'Foto dibatalkan. Ambil ulang.';
                });
              },
              backgroundColor: Colors.red,
              child: Icon(Icons.close, color: Colors.white),
            ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final cameraHeight = size.height * 0.55; 
    
    return Scaffold(
      appBar: AppBar(
        title: Text("Absensi Wajah"),
        backgroundColor: Colors.deepPurple,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: message.startsWith('✅') ? Colors.green.shade700 : (message.startsWith('❌') ? Colors.red : Colors.black87),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              
              Container(
                width: size.width * 0.9,
                height: cameraHeight,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey, width: 1),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.black,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FutureBuilder<void>(
                    future: initializeCamera, 
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.done) {
                        if (imageFile != null) {
                          return Image.file(
                            File(imageFile!.path),
                            fit: BoxFit.cover,
                          );
                        } else if(controller.value.isInitialized) {
                          return CameraPreview(controller);
                        } else {
                          return Center(child: Text("Kamera tidak tersedia.", style: TextStyle(color: Colors.white)));
                        }
                      } else if (snapshot.hasError) {
                         return Center(child: Text("Error: ${snapshot.error}", style: TextStyle(color: Colors.red)));
                      } else {
                        return Center(child: CircularProgressIndicator(color: Colors.white));
                      }
                    },
                  ),
                ),
              ),
              SizedBox(height: 20),
              
              _buildCameraControls(),
            ],
          ),
        ),
      ),
      
      floatingActionButton: 
      imageFile != null && message.startsWith('✅') ? FloatingActionButton.extended(
        heroTag: 'continueButton',
        onPressed: _isProcessing ? null : () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LoginScreen(imagePath: imageFile!.path), 
            ),
          );
        },
        label: Text('Lanjut Login', style: TextStyle(color: Colors.white)),
        icon: Icon(Icons.arrow_forward_ios, color: Colors.white),
        backgroundColor: Colors.deepPurpleAccent,
      ) : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}