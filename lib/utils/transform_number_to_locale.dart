// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.
//
// Chou To Do is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Chou To Do. If not, see <https://www.gnu.org/licenses/>.
String transformNumberToLocale(
    {required String number, required String localeTag}) {
  if (localeTag == 'ar') {
    final Map<String, String> arabicNumerals = {
      '0': '٠',
      '1': '١',
      '2': '٢',
      '3': '٣',
      '4': '٤',
      '5': '٥',
      '6': '٦',
      '7': '٧',
      '8': '٨',
      '9': '٩',
    };

    String formattedNumber = '';

    for (int i = 0; i < number.length; i++) {
      final String digit = number[i];
      if (arabicNumerals.containsKey(digit)) {
        formattedNumber += arabicNumerals[digit]!;
      } else {
        formattedNumber += digit;
      }
    }

    return formattedNumber;
  }
  return number; // Return the input number as is for other locales
}
