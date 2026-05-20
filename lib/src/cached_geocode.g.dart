// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cached_geocode.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CachedGeocodeAdapter extends TypeAdapter<CachedGeocode> {
  @override
  final int typeId = 0;

  @override
  CachedGeocode read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CachedGeocode(
      latitude: fields[0] as double,
      longitude: fields[1] as double,
      address: fields[2] as String,
      timestamp: fields[3] as DateTime,
    );
  }

  @override
  void write(BinaryWriter writer, CachedGeocode obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.latitude)
      ..writeByte(1)
      ..write(obj.longitude)
      ..writeByte(2)
      ..write(obj.address)
      ..writeByte(3)
      ..write(obj.timestamp);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CachedGeocodeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
