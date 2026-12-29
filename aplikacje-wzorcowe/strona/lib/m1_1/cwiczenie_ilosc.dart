/// Ilość składnika bez zbędnego „.0”, tak samo w maszynie wirtualnej,
/// w JavaScripcie i w WebAssembly: 2.0 → „2”, 2.5 → „2.5”.
String formatujIlosc(num ilosc) =>
    ilosc == ilosc.truncate() ? '${ilosc.truncate()}' : '$ilosc';
