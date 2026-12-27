import 'package:heliumapp/data/models/info_model.dart';
import 'package:heliumapp/data/sources/info_remote_data_source.dart';
import 'package:heliumapp/domain/repositories/info_repository.dart';

class InfoRepositoryImpl implements InfoRepository {
  final InfoRemoteDataSource remoteDataSource;

  InfoRepositoryImpl({required this.remoteDataSource});

  @override
  Future<InfoModel> getInfo() async {
    return remoteDataSource.getInfo();
  }
}
