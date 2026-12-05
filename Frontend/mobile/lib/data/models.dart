import 'package:flutter/material.dart';

enum UserRole { schoolAdmin, fleetManager, driver, attendant, parent }

extension UserRoleInfo on UserRole {
  String get label => switch (this) {
    UserRole.schoolAdmin => 'School Administrator',
    UserRole.fleetManager => 'Fleet Manager',
    UserRole.driver => 'Driver',
    UserRole.attendant => 'Attendant',
    UserRole.parent => 'Parent / Guardian',
  };
  IconData get icon => switch (this) {
    UserRole.schoolAdmin => Icons.school_rounded,
    UserRole.fleetManager => Icons.directions_bus_rounded,
    UserRole.driver => Icons.drive_eta_rounded,
    UserRole.attendant => Icons.support_agent_rounded,
    UserRole.parent => Icons.family_restroom_rounded,
  };
}

enum TripStatus {
  scheduled,
  ready,
  active,
  interrupted,
  completionPending,
  completed,
  cancelled,
}

extension TripStatusInfo on TripStatus {
  String get label => switch (this) {
    TripStatus.scheduled => 'Scheduled',
    TripStatus.ready => 'Ready to start',
    TripStatus.active => 'Active',
    TripStatus.interrupted => 'Interrupted',
    TripStatus.completionPending => 'Pending completion',
    TripStatus.completed => 'Completed',
    TripStatus.cancelled => 'Cancelled',
  };
}

class Vehicle {
  Vehicle({
    required this.id,
    required this.registration,
    required this.name,
    required this.model,
    required this.seats,
    required this.status,
    required this.odometer,
    required this.fuelPercent,
    this.approved = true,
  });
  final String id, registration, name, model;
  final int seats;
  String status;
  int odometer, fuelPercent;
  bool approved;
  bool get eligible => approved && status == 'Operational';
}

class StaffMember {
  StaffMember({
    required this.id,
    required this.name,
    required this.role,
    required this.phone,
    required this.status,
    required this.licence,
    required this.vehicleIds,
    this.contactVerified = true,
  });
  final String id;
  String name, phone, licence;
  DateTime? licenceExpiry;
  String identityDocument = 'Demo identity document';
  final UserRole role;
  String status;
  bool contactVerified;
  List<String> vehicleIds;
  bool get eligible =>
      contactVerified &&
      status == 'Verified' &&
      (role != UserRole.driver ||
          (licenceExpiry != null &&
              !licenceExpiry!.isBefore(DateTime(2026, 11, 23))));
}

class RouteStop {
  const RouteStop(this.name, this.time, {this.latitude, this.longitude});
  final double? latitude, longitude;
  final String name, time;
}

class SchoolRoute {
  SchoolRoute({
    required this.id,
    required this.code,
    required this.name,
    required this.stops,
    required this.distance,
    this.geometry,
  });
  Map<String, dynamic>? geometry;
  final String id, code;
  String name;
  List<RouteStop> stops;
  final String distance;
}

class DemoTrip {
  DemoTrip({
    required this.id,
    required this.routeId,
    required this.vehicleId,
    required this.driverId,
    required this.attendantId,
    required this.title,
    required this.startTime,
    required this.endTime,
    this.status = TripStatus.scheduled,
    this.driverConfirmed = false,
    this.attendantConfirmed = false,
    this.driverCompletion = false,
    this.attendantCompletion = false,
    this.operationalStatus = 'On schedule',
    this.delayMinutes = 0,
    this.recurring = false,
    List<String>? notes,
  }) : notes = notes ?? [];
  final String id;
  String routeId, vehicleId, driverId, attendantId, title;
  DateTime startTime, endTime;
  TripStatus status;
  bool driverConfirmed,
      attendantConfirmed,
      driverCompletion,
      attendantCompletion,
      recurring;
  String operationalStatus;
  int delayMinutes;
  final List<String> notes;
  bool get tracking =>
      status == TripStatus.active ||
      status == TripStatus.interrupted ||
      status == TripStatus.completionPending;
  bool get finished =>
      status == TripStatus.completed || status == TripStatus.cancelled;
}

class LinkedChild {
  const LinkedChild({
    required this.id,
    required this.name,
    required this.className,
    required this.admissionNumber,
    required this.routeId,
    required this.stop,
    required this.initials,
    required this.approved,
  });
  final String id, name, className, admissionNumber, routeId, stop, initials;
  final bool approved;
}

class Incident {
  Incident({
    required this.id,
    required this.tripId,
    required this.type,
    required this.description,
    required this.reporter,
    required this.time,
    this.resolved = false,
    this.resolution = '',
  });
  final String id, tripId, type, description, reporter;
  final DateTime time;
  bool resolved;
  String resolution;
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.audience,
    required this.time,
    this.status = 'Published',
    this.routeId,
  });
  final String status;
  final String? routeId;
  final String id, title, message, audience;
  final DateTime time;
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.read = false,
    this.routeId,
  });
  final String id, title, message;
  final String? routeId;
  final DateTime time;
  bool read;
}

class VehicleDocument {
  VehicleDocument({
    required this.id,
    required this.vehicleId,
    required this.name,
    required this.number,
    required this.expiry,
    required this.status,
    required this.asset,
    this.downloadUrl,
  });
  final String? downloadUrl;
  final String id, vehicleId, name, number, asset;
  DateTime expiry;
  String status;
}

class MaintenanceRecord {
  MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.title,
    required this.date,
    required this.type,
    required this.description,
    required this.cost,
    this.complete = false,
  });
  final String id, vehicleId, title, type, description;
  final DateTime date;
  final double cost;
  bool complete;
}

class AuditEntry {
  const AuditEntry(
    this.action,
    this.detail,
    this.time, [
    this.actor = 'Demo system',
  ]);
  final String action, detail, actor;
  final DateTime time;
}

class GuardianAccount {
  GuardianAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.childIds,
    required this.approvedChildIds,
    this.contactVerified = true,
  });
  final String id;
  String name, email, phone;
  final Set<String> childIds, approvedChildIds;
  bool contactVerified;
}

class SchoolAdministrator {
  SchoolAdministrator({
    required this.id,
    required this.name,
    required this.email,
    this.active = false,
    this.primary = false,
    this.contactVerified = false,
  });
  final String id, name, email;
  bool active, primary, contactVerified;
}

/// A fictional, single-use local invitation. Production acceptance and token
/// storage require an authenticated service; this record sends no message.
class DemoInvitation {
  DemoInvitation({
    required this.accountId,
    required this.email,
    required this.code,
    required this.expiresAt,
  });
  final String accountId, email, code;
  DateTime expiresAt;
  bool accepted = false;
}

class VehicleDraft {
  VehicleDraft({
    required this.id,
    this.registration = '',
    this.manufacturer = '',
    this.model = '',
    this.year = '2026',
    this.capacity = 40,
    this.chassis = '',
    this.engine = '',
    this.ownership = 'School owned',
    this.driverId = '',
    this.attendantId = '',
    this.photo = false,
    this.stage = 0,
  });
  final String id;
  String registration,
      manufacturer,
      model,
      year,
      chassis,
      engine,
      ownership,
      driverId,
      attendantId;
  int capacity, stage;
  bool photo;
}
