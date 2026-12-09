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
class FormatHelper {
  String formatNumber({required String type, double amount = 0}) {
    double number = 0;
    bool allowLetters = false;
    bool allowDots = false;
    int fractionDigitsNumber = 2;

    if (type == "profile") {
      number = amount;
      allowDots = true;
      allowLetters = true;
    }

    if (allowLetters) {
      return _abbreviateNumber(
          number: number,
          allowDots: allowDots,
          fractionDigitsNumber: fractionDigitsNumber);
    } else {
      String numberStr =
          number.toStringAsFixed(fractionDigitsNumber).toString();
      String formattedNumber = '';

      for (int i = 0; i < numberStr.length; i++) {
        formattedNumber += numberStr[i];
        if ((numberStr.length - i - 1) % 3 == 0 && i != numberStr.length - 1) {
          formattedNumber += ' ';
        }
      }

      return formattedNumber;
    }
  }

  String formatNumberWithCommas({required double amount, required isDecimal}) {
    String numberStr = amount.toStringAsFixed(2);
    List<String> parts = numberStr.split('.');

    String integerPart = parts[0];
    String fractionalPart = parts[1];

    StringBuffer formattedInteger = StringBuffer();

    for (int i = 0; i < integerPart.length; i++) {
      formattedInteger.write(integerPart[i]);
      if ((integerPart.length - i - 1) % 3 == 0 &&
          i != integerPart.length - 1) {
        formattedInteger.write(',');
      }
    }

    if (!isDecimal) return '${formattedInteger.toString()}';

    return '${formattedInteger.toString()}.$fractionalPart';
  }

  String formatAddressSolana({required String addressSolana}) {
    String formattedAddressSolana = '';

    String addressSolanaFirst4 = addressSolana.substring(0, 4);

    String addressSolanaLast4 =
        addressSolana.substring(addressSolana.length - 4);

    formattedAddressSolana = "$addressSolanaFirst4...$addressSolanaLast4";
    return formattedAddressSolana;
  }

  String formatTime(
      {required int seconds,
      required String formatType,
      required bool isShowZero,
      required bool isShowLetters}) {
    int hours = seconds ~/ 3600;
    int minutes = (seconds % 3600) ~/ 60;
    int remainingSeconds = seconds % 60;

    // String localeTag = Provider.of<ProviderLanguage>(context, listen: true)
    //     .currentLanguage
    //     .languageCode;
    String localeTag = "en";

    if (seconds <= 59) {
      return '${transformNumberToLocale(number: remainingSeconds.toString().padLeft(2, '0'), localeTag: localeTag).toString()}s';
    }

    if (formatType == "hm")
      return (((isShowZero && hours == 0) || (hours > 0)
              ? '${transformNumberToLocale(number: hours.toString().padLeft(1, '0'), localeTag: localeTag).toString()}${isShowLetters ? 'h' : ''}:'
              : '') +
          ((isShowZero && minutes == 0) || (minutes > 0)
              ? '${transformNumberToLocale(number: minutes.toString().padLeft(2, '0'), localeTag: localeTag).toString()}${isShowLetters ? 'm' : ''}'
              : ''));
    if (formatType == "hms")
      return (((isShowZero && hours == 0) ||
                  (hours > 0)
              ? '${transformNumberToLocale(number: hours.toString().padLeft(2, '0'), localeTag: localeTag).toString()}${isShowLetters ? 'h' : ''}:'
              : '') +
          ((isShowZero && minutes == 0) || (minutes > 0)
              ? '${transformNumberToLocale(number: minutes.toString().padLeft(2, '0'), localeTag: localeTag).toString()}${isShowLetters ? 'm' : ''}:'
              : '') +
          ((isShowZero && remainingSeconds == 0) || (remainingSeconds > 0)
              ? '${transformNumberToLocale(number: remainingSeconds.toString().padLeft(2, '0'), localeTag: localeTag).toString()}${isShowLetters ? 's' : ''}'
              : ''));
    return '';
  }

  // formatTime modified
  String adsFormatTime({required int seconds}) {
    int hours = seconds ~/ 3600;

    // String localeTag = Provider.of<ProviderLanguage>(context, listen: true)
    //     .currentLanguage
    //     .languageCode;
    String localeTag = "en";

    if (seconds <= 59) {
      return '~1m';
    }

    if (seconds <= 599) {
      return '~10m';
    }

    if (seconds <= 1799) {
      return '~30m';
    }

    if (seconds <= 3599) {
      return '~1h';
    }

    return '${transformNumberToLocale(number: hours.toString().padLeft(1, '0'), localeTag: localeTag).toString()}h';
    // return '${transformNumberToLocale(number: hours.toString().padLeft(1, '0'), localeTag: localeTag).toString()}h:'
    //     '${transformNumberToLocale(number: minutes.toString().padLeft(2, '0'), localeTag: localeTag).toString()}m';
  }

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

  List<int> intToBytes({required int value}) {
    List<int> bytes = [];
    while (value != 0) {
      bytes.insert(0, value & 0xFF);
      value >>= 8;
    }
    return bytes;
  }

  String _abbreviateNumber({
    required double number,
    required bool allowDots,
    required int fractionDigitsNumber,
  }) {
    double tmpNumber = 0.0;
    int fractionDigits = 0;

    if (number >= 1000000000000) {
      /// 1,000,000,000,000
      tmpNumber = (number / 1000000000000);
      if (_hasDecimalPart(value: tmpNumber) && allowDots) {
        fractionDigits = fractionDigitsNumber;
      }
      return '${tmpNumber.toStringAsFixed(fractionDigits)}T';
    } else if (number >= 1000000000) {
      /// 1,000,000,000
      tmpNumber = (number / 1000000000);
      if (_hasDecimalPart(value: tmpNumber) && allowDots) {
        fractionDigits = fractionDigitsNumber;
      }
      return '${tmpNumber.toStringAsFixed(fractionDigits)}B';
    } else if (number >= 1000000) {
      /// 1,000,000
      tmpNumber = (number / 1000000);
      if (_hasDecimalPart(value: tmpNumber) && allowDots) {
        fractionDigits = fractionDigitsNumber;
      }
      return '${tmpNumber.toStringAsFixed(fractionDigits)}M';
    } else if (number >= 1000) {
      /// 1,000
      tmpNumber = (number / 1000);
      if (_hasDecimalPart(value: tmpNumber) && allowDots) {
        fractionDigits = fractionDigitsNumber;
      }

      return '${tmpNumber.toStringAsFixed(fractionDigits)}K';
    } else {
      if (_hasDecimalPart(value: number) && allowDots) {
        fractionDigits = fractionDigitsNumber;
      }
      return number.toStringAsFixed(fractionDigits);
    }
  }

  bool _hasDecimalPart({required double value}) {
    String valueString = value.toString();
    int dotIndex = valueString.indexOf('.');

    if (dotIndex == -1) {
      // No decimal point, so no decimal part
      return false;
    } else {
      // Check if there is any digit after the decimal point
      String decimalPart = valueString.substring(dotIndex + 1);
      return decimalPart.contains(RegExp(r'[1-9]'));
    }
  }
}
