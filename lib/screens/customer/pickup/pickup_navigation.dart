import 'package:flutter/material.dart';

/// Name given to every screen of the pre-order flow (branch, menu, checkout).
///
/// Closing the flow after an order is placed must remove only these screens. Popping "until the first route"
/// is wrong: the customer area is not always the app's first route (in the combined app it sits on top of the
/// staff sign-in), so Back from the order would land on the wrong screen.
const pickupFlowRouteName = '/customer/pickup-flow';

/// A route of the pre-order flow, marked so [closePickupFlow] can find it.
Route<T> pickupFlowRoute<T>(WidgetBuilder builder) => MaterialPageRoute<T>(
  settings: const RouteSettings(name: pickupFlowRouteName),
  builder: builder,
);

/// Removes the pre-order flow screens from the stack and leaves everything below them untouched.
void closePickupFlow(NavigatorState navigator) =>
    navigator.popUntil((route) => route.settings.name != pickupFlowRouteName);
