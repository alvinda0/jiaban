import 'package:equatable/equatable.dart';
import '../../../data/models/user_response.dart';

abstract class UserState extends Equatable {
  const UserState();

  @override
  List<Object> get props => [];
}

class UserInitial extends UserState {}

class UserLoading extends UserState {}

class UserLoaded extends UserState {
  final UserData userData;

  const UserLoaded(this.userData);

  @override
  List<Object> get props => [userData];
}

class UserError extends UserState {
  final String message;

  const UserError(this.message);

  @override
  List<Object> get props => [message];
}