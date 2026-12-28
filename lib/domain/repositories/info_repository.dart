import 'package:heliumapp/data/models/info_model.dart';

abstract class InfoRepository {
  /// Returns runtime configuration from `GET /info/`, always from the server.
  Future<InfoModel> getInfo();
}
