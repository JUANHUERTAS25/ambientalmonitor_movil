// ============================================================================
// CAPTURE FORM PROVIDER
// Mantiene el estado del formulario entre cambios de pantalla
// ============================================================================

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:io';

class CaptureFormProvider extends ChangeNotifier {
  // Campos del formulario
  File? _capturedImage;
  Position? _currentPosition;
  String? _selectedCategoria;
  String _observacion = '';
  
  // Estado
  bool _isCapturingLocation = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  // =========================================================================
  // GETTERS
  // =========================================================================
  File? get capturedImage => _capturedImage;
  Position? get currentPosition => _currentPosition;
  String? get selectedCategoria => _selectedCategoria;
  String get observacion => _observacion;
  bool get isCapturingLocation => _isCapturingLocation;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  // =========================================================================
  // SETTERS
  // =========================================================================

  /// Establecer imagen capturada
  void setCapturedImage(File? image) {
    _capturedImage = image;
    notifyListeners();
  }

  /// Establecer posición actual
  void setCurrentPosition(Position? position) {
    _currentPosition = position;
    notifyListeners();
  }

  /// Establecer categoría seleccionada
  void setSelectedCategoria(String? categoria) {
    _selectedCategoria = categoria;
    notifyListeners();
  }

  /// Establecer observación
  void setObservacion(String observacion) {
    _observacion = observacion;
    notifyListeners();
  }

  /// Establecer estado de captura de ubicación
  void setIsCapturingLocation(bool value) {
    _isCapturingLocation = value;
    notifyListeners();
  }

  /// Establecer estado de guardado
  void setIsSaving(bool value) {
    _isSaving = value;
    notifyListeners();
  }

  /// Establecer mensaje de error
  void setErrorMessage(String? message) {
    _errorMessage = message;
    _successMessage = null;
    notifyListeners();
  }

  /// Establecer mensaje de éxito
  void setSuccessMessage(String? message) {
    _successMessage = message;
    _errorMessage = null;
    notifyListeners();
  }

  // =========================================================================
  // ACCIONES
  // =========================================================================

  /// Limpiar formulario
  void clearForm() {
    _capturedImage = null;
    _currentPosition = null;
    _selectedCategoria = null;
    _observacion = '';
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();
  }

  /// Validar si todos los campos están completos
  bool isFormValid() {
    return _capturedImage != null &&
        _currentPosition != null &&
        _selectedCategoria != null &&
        _observacion.isNotEmpty;
  }

  /// Obtener resumen del formulario
  String getFormSummary() {
    List<String> status = [];
    status.add(_capturedImage != null ? '✅ Foto' : '❌ Foto');
    status.add(_currentPosition != null ? '✅ Ubicación' : '❌ Ubicación');
    status.add(_selectedCategoria != null ? '✅ Categoría' : '❌ Categoría');
    status.add(_observacion.isNotEmpty ? '✅ Observación' : '❌ Observación');
    return status.join(' • ');
  }
}
