import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../service/map_config.dart';
import '../theme/app_colors.dart';


// Marcadores 
class MapMarkers {
  MapMarkers._();

  //pino
  static Marker pin(LatLng point, {Color color = AppColors.colorSecondary}) {
    return Marker(
      point: point,
      width: 44,
      height: 44,
      alignment: Alignment.topCenter,
      child: Icon(Icons.location_on, size: 44, color: color),
    );
  }

  //posição do usuário (ocal atual)
  static Marker userDot(LatLng point) {
    return Marker(
      point: point,
      width: 22,
      height: 22,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.colorPrimary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4)],
        ),
      ),
    );
  }
}

// Mapa usado como fundo das telas.
class MapBackground extends StatefulWidget {
  const MapBackground({
    super.key,
    this.dimmed = false,
    this.center,
    this.zoom,
    this.fitPoints = const [],
    this.markers = const [],
    this.polylines = const [],
    this.userLocation,
    this.controller,
    this.children = const [],
  });

  // Escurece o mapa e desativa os gestos (painel em primeiro plano).
  final bool dimmed;

  // Centro do mapa. Se mudar, o mapa se move até ele.
  final LatLng? center;
  final double? zoom;

  // Se tiver 2+ pontos, a câmera enquadra todos (ex.: origem, destino, rota).
  final List<LatLng> fitPoints;

  final List<Marker> markers;
  final List<Polyline> polylines;

  // posição do usuário (desenha a bolinha azul).
  final LatLng? userLocation;

  // para mover/ajustar a câmera
  final MapController? controller;

  /// Widgets desenhados por cima do mapa (não geográficos).
  final List<Widget> children;

  @override
  State<MapBackground> createState() => _MapBackgroundState();
}

class _MapBackgroundState extends State<MapBackground> {
  late final MapController _controller = widget.controller ?? MapController();

  /// Margem para a rota não ficar escondida atrás do painel inferior.
  EdgeInsets get _fitPadding {
    final h = MediaQuery.of(context).size.height;
    return EdgeInsets.fromLTRB(48, 96, 48, h * 0.5);
  }

  CameraFit _cameraFit(List<LatLng> points) => CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: _fitPadding,
      );

  @override
  void didUpdateWidget(MapBackground old) {
    super.didUpdateWidget(old);

    final fit = widget.fitPoints;
    if (fit.length >= 2) {
      if (!_samePoints(fit, old.fitPoints)) {
        _afterFrame(() => _controller.fitCamera(_cameraFit(fit)));
      }
    } else if (widget.center != null && widget.center != old.center) {
      _afterFrame(() => _controller.move(
            widget.center!,
            widget.zoom ?? MapConfig.defaultZoom,
          ));
    }
  }

  bool _samePoints(List<LatLng> a, List<LatLng> b) =>
      a.length == b.length &&
      (a.isEmpty || (a.first == b.first && a.last == b.last));

  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        action();
      } catch (_) {
        // O mapa pode ainda não estar pronto; ignora.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final fit = widget.fitPoints;
    final interaction = InteractionOptions(
      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
    );

    final options = fit.length >= 2
        ? MapOptions(
            initialCameraFit: _cameraFit(fit),
            backgroundColor: AppColors.mapBase,
            interactionOptions: interaction,
          )
        : MapOptions(
            initialCenter: widget.center ?? MapConfig.defaultCenter,
            initialZoom: widget.zoom ?? MapConfig.defaultZoom,
            backgroundColor: AppColors.mapBase,
            interactionOptions: interaction,
          );

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: widget.dimmed,
          child: FlutterMap(
            mapController: _controller,
            options: options,
            children: [
              TileLayer(
                urlTemplate: MapConfig.tileUrl,
                userAgentPackageName: MapConfig.userAgentPackage,
              ),
              if (widget.polylines.isNotEmpty)
                PolylineLayer(polylines: widget.polylines),
              MarkerLayer(
                markers: [
                  ...widget.markers,
                  if (widget.userLocation != null)
                    MapMarkers.userDot(widget.userLocation!),
                ],
              ),
            ],
          ),
        ),
        ...widget.children,
        // Atribuição exigida pelo OpenStreetMap (fica no topo, visível).
        Positioned(
          top: MediaQuery.of(context).padding.top + 4,
          right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white70,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 9, color: Colors.black87),
            ),
          ),
        ),
        if (widget.dimmed) const ColoredBox(color: AppColors.mapOverlay),
      ],
    );
  }
}

// Tela com mapa ao fundo e um painel ancorado embaixo.
class MapOverlay extends StatelessWidget {
  const MapOverlay({
    super.key,
    required this.overlay,
    this.dimmed = false,
    this.center,
    this.zoom,
    this.fitPoints = const [],
    this.markers = const [],
    this.polylines = const [],
    this.userLocation,
    this.mapController,
    this.mapChildren = const [],
  });

  final Widget overlay;
  final bool dimmed;
  final LatLng? center;
  final double? zoom;
  final List<LatLng> fitPoints;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final LatLng? userLocation;
  final MapController? mapController;
  final List<Widget> mapChildren;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mapBase,
      body: Stack(
        children: [
          Positioned.fill(
            child: MapBackground(
              dimmed: dimmed,
              center: center,
              zoom: zoom,
              fitPoints: fitPoints,
              markers: markers,
              polylines: polylines,
              userLocation: userLocation,
              controller: mapController,
              children: mapChildren,
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: overlay),
        ],
      ),
    );
  }
}