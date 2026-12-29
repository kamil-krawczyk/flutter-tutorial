import 'package:go_router/go_router.dart';

import 'ekrany.dart';

/// Trasy strony z przepisami: lista pod `/` i przepis pod `/przepis/<id>`.
/// Przepis jest trasą podrzędną listy, więc wejście wprost na jego adres
/// buduje pod nim listę, a strzałka w pasku aplikacji do niej wraca.
GoRouter utworzRouter({String poczatek = '/'}) => GoRouter(
  initialLocation: poczatek,
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const EkranListy(),
      routes: [
        GoRoute(
          path: 'przepis/:id',
          builder: (context, state) =>
              EkranPrzepisu(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => EkranBrakuStrony(adres: state.uri.path),
);
