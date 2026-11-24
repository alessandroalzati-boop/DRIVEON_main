import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'user_provider.dart';
import '../services/car_pricing_service.dart';
import '../services/car_service.dart';
import '../widgets/car_card.dart';
import 'car_details_screen.dart';

// Conserva i dati dell'auto insieme alla sua scheda grafica.
class _CatalogCar {
  final String brand;
  final String model;
  final CarCard card;

  const _CatalogCar({
    required this.brand,
    required this.model,
    required this.card,
  });
}

class CatalogScreen extends StatefulWidget {
  final VoidCallback? onFavoritesChanged;
  final VoidCallback? onRentalChanged;
  final String searchQuery;

  const CatalogScreen({
    super.key,
    this.onFavoritesChanged,
    this.onRentalChanged,
    this.searchQuery = '',
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final CarService _carService = CarService();

  late Future<List<_CatalogCar>> _carsFuture;

  @override
  void initState() {
    super.initState();
    _carsFuture = _loadCars();
  }

  // CARICA LE AUTO
  Future<List<_CatalogCar>> _loadCars() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);

    final vehicles = await _carService.getCarsFromCatalog();

    final List<_CatalogCar> cars = [];

    for (final car in vehicles) {
      final year = int.tryParse(car.anno) ?? DateTime.now().year;

      final priceResult = await CarPricingService.fetchPriceForCar(
        car.marca,
        car.modello,
        year: year,
        vin: car.vin,
      );

      final image = await CarPricingService.fetchImageForCar(
        brand: car.marca,
        model: car.modello,
        vin: car.vin,
        year: year,
      );

      final description =
          '${car.marca} ${car.modello} del ${car.anno}, alimentazione ${car.alimentazione}, cambio ${car.cambio}. Potenza ${car.potenza} CV, cilindrata ${car.cilindrata}L.';

      final safeMileage = car.chilometraggio.isNotEmpty
          ? car.chilometraggio
          : 'N/A';

      final safeRegion = car.maps.isNotEmpty ? car.maps : 'Europa';

      final safeFuel = car.alimentazione.isNotEmpty
          ? car.alimentazione
          : 'Benzina';

      final safeTransmission = car.cambio.isNotEmpty
          ? car.cambio
          : 'Automatico';

      final carCard = CarCard(
        vin: car.vin,
        brand: car.marca,
        model: car.modello,
        price: priceResult.price,
        image: image,
        year: year,
        mileage: safeMileage,
        fuel: safeFuel,
        transmission: safeTransmission,
        description: description,
        location: safeRegion,

        isFavorite: userProvider.favoriteVins.contains(car.vin),

        onFavoriteToggle: () {
          userProvider.toggleFavorite(car.vin);
          widget.onFavoritesChanged?.call();

          setState(() {
            _carsFuture = _loadCars();
          });
        },

        onPurchaseConfirmed: (purchasedVin, quantity) async {
          await userProvider.addRental(purchasedVin);
          widget.onRentalChanged?.call();

          if (mounted) {
            setState(() {
              _carsFuture = _loadCars();
            });
          }
        },

        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CarDetailsScreen(
                brand: car.marca,
                model: car.modello,
                price: priceResult.price,
                image: image,
                year: year,
                mileage: safeMileage,
                region: safeRegion,
                fuel: safeFuel,
                transmission: safeTransmission,
                description: description,
              ),
            ),
          );
        },
      );

      cars.add(
        _CatalogCar(brand: car.marca, model: car.modello, card: carCard),
      );
    }

    return cars;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0E12),

      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0E12),
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'Car catalog',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      body: FutureBuilder<List<_CatalogCar>>(
        future: _carsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Unable to load cars',
                style: TextStyle(color: Colors.white70),
              ),
            );
          }

          final allCars = snapshot.data ?? [];

          if (allCars.isEmpty) {
            return const Center(
              child: Text(
                'No cars available',
                style: TextStyle(color: Colors.white70),
              ),
            );
          }

          // FILTRO DELLA RICERCA
          final query = widget.searchQuery.trim().toLowerCase();

          final filteredCars = query.isEmpty
              ? allCars
              : allCars.where((car) {
                  final brand = car.brand.toLowerCase();
                  final model = car.model.toLowerCase();
                  final fullName = '$brand $model';

                  return brand.contains(query) ||
                      model.contains(query) ||
                      fullName.contains(query);
                }).toList();

          // NESSUN RISULTATO
          if (filteredCars.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.search_off,
                      color: Colors.white54,
                      size: 55,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Nessuna auto trovata',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Non abbiamo trovato auto per "$query".',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // MOSTRA LE AUTO FILTRATE
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              if (query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    'Risultati per "$query" (${filteredCars.length})',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),

              GridView.builder(
                itemCount: filteredCars.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 500,
                ),
                itemBuilder: (context, index) {
                  return filteredCars[index].card;
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
