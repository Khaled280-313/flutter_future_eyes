import 'package:equatable/equatable.dart';

/// حالة الاتصال بالنظارة
/// Glasses connection status
enum ConnectionType { bluetooth, wifi }

enum ConnectionState { disconnected, connecting, connected, error }

/// نموذج حالة الاتصال
class ConnectionStatus extends Equatable {
  final ConnectionType type;
  final ConnectionState state;
  final String? message;

  const ConnectionStatus({
    required this.type,
    this.state = ConnectionState.disconnected,
    this.message,
  });

  ConnectionStatus copyWith({
    ConnectionState? state,
    String? message,
  }) {
    return ConnectionStatus(
      type: type,
      state: state ?? this.state,
      message: message ?? this.message,
    );
  }

  @override
  List<Object?> get props => [type, state, message];
}
