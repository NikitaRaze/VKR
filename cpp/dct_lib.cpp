#define NOMINMAX
#include <windows.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <numbers>
#include <stdexcept>
#include <string>
#include <opencv2/core.hpp>

// =============================================================================
// CSD-умножения, полностью повторяющие функции из модуля dct8_1d_pipeline.sv
// =============================================================================
inline int mult_e_sub_d(int x) { return -((x << 6) + (x << 3) - x); }
inline int mult_e_add_d(int x) { return (x << 8) + (x << 6) + (x << 5) + (x << 1) + x; }
inline int mult_d(int x)       { return (x << 8) - (x << 6) + (x << 4) + (x << 2) + x; }
inline int mult_b(int x)       { return (x << 8) - (x << 3) + (x << 1) + x; }
inline int mult_g_sub_b(int x) { return -(x << 8) + (x << 6) - (x << 3) - x; }
inline int mult_g_add_b(int x) { return (x << 8) + (x << 5) + (x << 4) - (x << 2) + x; }
inline int mult_f(int x)       { return (x << 7) + (x << 3) + (x << 1) + x; }
inline int mult_c_sub_f(int x) { return (x << 7) + (x << 6) + (x << 2); }
inline int mult_c_add_f(int x) { return (x << 9) - (x << 5) - (x << 3) + x; }
inline int mult_h(int x)       { return (x << 8) + (x << 6) + (x << 5) + (x << 3) + (x << 1); }

// =============================================================================
// Потактовая программная модель 1D DCT конвейера (8 стадий Лёффлера)
// =============================================================================
void rtl_1d_dct(const int in[8], int out[8]) {
    // Стадия 1: Входные бабочки
    int s1[8];
    s1[0] = in[0] + in[7];
    s1[1] = in[1] + in[6];
    s1[2] = in[2] + in[5];
    s1[3] = in[3] + in[4];
    s1[4] = in[3] - in[4];
    s1[5] = in[2] - in[5];
    s1[6] = in[1] - in[6];
    s1[7] = in[0] - in[7];

    // Стадия 2
    int s2[10];
    s2[0] = s1[0] + s1[3];
    s2[1] = s1[1] + s1[2];
    s2[2] = s1[1] - s1[2];
    s2[3] = s1[0] - s1[3];
    s2[4] = mult_e_sub_d(s1[7]);
    s2[5] = s1[5];
    s2[6] = s1[6];
    s2[7] = mult_e_add_d(s1[4]);
    s2[8] = s1[4] + s1[7];
    s2[9] = s1[5] + s1[6];

    // Стадия 3
    int s3[10];
    s3[0] = s2[0] + s2[1];
    s3[1] = s2[0] - s2[1];
    s3[2] = s2[2];
    s3[3] = s2[3];
    s3[4] = s2[4];
    s3[5] = mult_g_sub_b(s2[6]);
    s3[6] = mult_g_add_b(s2[5]);
    s3[7] = s2[7];
    s3[8] = mult_d(s2[8]);
    s3[9] = mult_b(s2[9]);

    // Стадия 4
    int s4[9];
    s4[0] = s3[0];
    s4[1] = s3[1];
    s4[2] = s3[2];
    s4[3] = s3[3];
    s4[4] = s3[8] + s3[4];
    s4[5] = s3[9] + s3[5];
    s4[6] = s3[9] - s3[6];
    s4[7] = s3[8] - s3[7];
    s4[8] = s3[2] + s3[3];

    // Стадия 5
    int s5[9];
    s5[0] = s4[0];
    s5[1] = s4[1];
    s5[2] = s4[2];
    s5[3] = s4[3];
    s5[4] = s4[4] + s4[6];
    s5[5] = s4[7] - s4[5];
    s5[6] = s4[4] - s4[6];
    s5[7] = s4[7] + s4[5];
    s5[8] = mult_f(s4[8]);

    // Стадия 6
    int s6[9];
    s6[0] = s5[0];
    s6[1] = s5[1];
    s6[2] = mult_c_sub_f(s5[3]);
    s6[3] = mult_c_add_f(s5[2]);
    s6[4] = s5[7] - s5[4];
    s6[5] = s5[5];
    s6[6] = s5[6];
    s6[7] = s5[7] + s5[4];
    s6[8] = s5[8];

    // Стадия 7
    int s7[8];
    s7[0] = s6[0];
    s7[1] = s6[1];
    s7[2] = s6[8] + s6[2];
    s7[3] = s6[8] - s6[3];
    s7[4] = s6[4];
    s7[5] = mult_h(s6[5]);
    s7[6] = mult_h(s6[6]);
    s7[7] = s6[7];

    // Стадия 8: Сдвиги
    out[0] = s7[0];
    out[4] = s7[1];
    out[2] = s7[2] >> 8;
    out[6] = s7[3] >> 8;
    out[7] = s7[4] >> 8;
    out[3] = s7[5] >> 16;
    out[5] = s7[6] >> 16;
    out[1] = s7[7] >> 8;
}

// Факторизация Лёффлера с вещественными множителями. Масштаб выхода sqrt(8).
void floating_1d_dct(const double in[8], double out[8]) {
    constexpr double pi = std::numbers::pi;
    static const double sqrt2 = std::sqrt(2.0);
    static const double b = std::cos(pi / 16);
    static const double c = sqrt2 * std::cos(pi / 8);
    static const double d = std::cos(3 * pi / 16);
    static const double e = std::cos(5 * pi / 16);
    static const double f = sqrt2 * std::cos(3 * pi / 8);
    static const double g = std::cos(7 * pi / 16);

    const double sum_outer = in[0] + in[7];
    const double sum_second = in[1] + in[6];
    const double sum_third = in[2] + in[5];
    const double sum_inner = in[3] + in[4];
    const double even_outer = sum_outer - sum_inner;
    const double even_inner = sum_second - sum_third;

    out[0] = sum_outer + sum_inner + sum_second + sum_third;
    out[4] = sum_outer + sum_inner - sum_second - sum_third;
    out[2] = c * even_outer + f * even_inner;
    out[6] = f * even_outer - c * even_inner;

    const double diff_outer = in[0] - in[7];
    const double diff_second = in[1] - in[6];
    const double diff_third = in[2] - in[5];
    const double diff_inner = in[3] - in[4];
    const double rotated4 = d * diff_inner + e * diff_outer;
    const double rotated5 = b * diff_third + g * diff_second;
    const double rotated6 = b * diff_second - g * diff_third;
    const double rotated7 = d * diff_outer - e * diff_inner;
    const double odd_lower = rotated4 + rotated6;
    const double odd_upper = rotated7 + rotated5;

    out[1] = odd_upper + odd_lower;
    out[7] = odd_upper - odd_lower;
    out[3] = sqrt2 * (rotated7 - rotated5);
    out[5] = sqrt2 * (rotated4 - rotated6);
}

template <typename T>
void transform_2d(const T (&input)[8][8], T (&output)[8][8],
                  void (*transform_1d)(const T*, T*)) {
    T rows[8][8];
    for (int r = 0; r < 8; ++r) {
        transform_1d(input[r], rows[r]);
    }
    for (int c = 0; c < 8; ++c) {
        T column[8], transformed[8];
        for (int r = 0; r < 8; ++r) {
            column[r] = rows[r][c];
        }
        transform_1d(column, transformed);
        for (int r = 0; r < 8; ++r) {
            output[r][c] = transformed[r];
        }
    }
}

struct DeviationStats {
    std::int64_t differences = 0;
    double max_absolute = 0;
    double sum_absolute = 0;
    double sum_squared = 0;

    void add(double actual, double reference) {
        const double absolute = std::abs(actual - reference);
        differences += absolute != 0;
        max_absolute = std::max(max_absolute, absolute);
        sum_absolute += absolute;
        sum_squared += absolute * absolute;
    }

    void merge(const DeviationStats& block) {
        differences += block.differences;
        max_absolute = std::max(max_absolute, block.max_absolute);
        sum_absolute += block.sum_absolute;
        sum_squared += block.sum_squared;
    }

    void print(std::int64_t count) const {
        std::cout << std::defaultfloat << std::setprecision(8)
                  << "Максимальное абсолютное отклонение = " << max_absolute << '\n'
                  << "Среднее абсолютное отклонение = " << sum_absolute / count << '\n'
                  << "Среднеквадратическое отклонение = " << std::sqrt(sum_squared / count) << '\n';
    }
};

void compare_integer_block(const int (&raw_input)[8][8], std::istream* modelsim_file,
                           DeviationStats& total) {
    int rtl_final[8][8];
    transform_2d(raw_input, rtl_final, rtl_1d_dct);

    std::cout << "\n=== 2. Ручная целочисленная модель аппаратной схемы ===\n";
    for (auto& row : rtl_final) {
        for (int& coefficient : row) {
            coefficient >>= 3; // Финальный сдвиг аппаратной схемы
            std::cout << std::setw(8) << coefficient << ' ';
        }
        std::cout << "\n";
    }

    if (modelsim_file == nullptr) {
        return;
    }

    // В файле ModelSim каждая строка содержит столбец коэффициентов.
    int modelsim[8][8];
    for (int c = 0; c < 8; ++c) {
        for (int r = 0; r < 8; ++r) {
            if (!(*modelsim_file >> modelsim[r][c])) {
                throw std::runtime_error("Не хватает коэффициентов в файле ModelSim");
            }
        }
    }

    DeviationStats block;
    std::cout << "\n=== 3. Результат ModelSim ===\n";
    for (int r = 0; r < 8; ++r) {
        for (int c = 0; c < 8; ++c) {
            std::cout << std::setw(8) << modelsim[r][c] << " ";
            block.add(modelsim[r][c], rtl_final[r][c]);
        }
        std::cout << "\n";
    }
    std::cout << "Ручная модель / ModelSim: совпало " << 64 - block.differences << "/64\n";
    block.print(64);
    total.merge(block);
}

void compare_block(const double (&input)[8][8], std::istream* modelsim_file,
                   DeviationStats& integer_total, DeviationStats& floating_total) {
    cv::Mat image(8, 8, CV_64F), opencv_out;
    int pixels[8][8];
    bool all_integer = true;
    for (int r = 0; r < 8; ++r) {
        std::copy_n(input[r], 8, image.ptr<double>(r));
        for (int c = 0; c < 8; ++c) {
            pixels[r][c] = static_cast<int>(input[r][c]);
            all_integer &= input[r][c] == pixels[r][c];
        }
    }
    if (modelsim_file != nullptr && !all_integer) {
        throw std::runtime_error("Для сравнения с ModelSim входные значения должны быть целыми");
    }

    cv::dct(image, opencv_out);
    std::cout << "=== 1. Двумерное дискретное косинусное преобразование через OpenCV ===\n"
              << std::fixed << std::setprecision(6);
    for (int r = 0; r < 8; ++r) {
        for (int c = 0; c < 8; ++c) {
            std::cout << std::setw(13) << opencv_out.at<double>(r, c) << ' ';
        }
        std::cout << '\n';
    }
    double coefficients[8][8];
    transform_2d(input, coefficients, floating_1d_dct);
    DeviationStats block;
    std::cout << "\n=== Ручное преобразование Лёффлера с плавающей точкой ===\n"
              << std::fixed << std::setprecision(6);
    for (int r = 0; r < 8; ++r) {
        for (int c = 0; c < 8; ++c) {
            const double normalized = coefficients[r][c] / 8.0;
            std::cout << std::setw(13) << normalized << ' ';
            block.add(normalized, opencv_out.at<double>(r, c));
        }
        std::cout << '\n';
    }
    std::cout << "Отклонения ручного преобразования с плавающей точкой от OpenCV\n";
    block.print(64);
    floating_total.merge(block);
    if (all_integer) {
        compare_integer_block(pixels, modelsim_file, integer_total);
    }
}

int main(int argc, char* argv[]) {
    SetConsoleOutputCP(CP_UTF8);
    SetConsoleCP(CP_UTF8);
    if (argc > 3) {
        std::cerr << "Использование: dct_lib.exe [файл_блоков [файл_коэффициентов_ModelSim]]\n";
        return 1;
    }

    try {
        DeviationStats integer_total, floating_total;
        // Запуск без аргументов сохраняет исходный пример с числами 0..63.
        if (argc == 1) {
            double block[8][8];
            for (int r = 0; r < 8; ++r) {
                for (int c = 0; c < 8; ++c) {
                    block[r][c] = r * 8 + c;
                }
            }
            compare_block(block, nullptr, integer_total, floating_total);
            return 0;
        }

        std::ifstream input_file(argv[1]);
        int width, height;
        if (!(input_file >> width >> height) || width <= 0 || height <= 0) {
            throw std::runtime_error("Не удалось прочитать размеры из файла блоков");
        }

        std::ifstream modelsim_file;
        if (argc == 3) {
            modelsim_file.open(argv[2]);
            int modelsim_width, modelsim_height;
            if (!(modelsim_file >> modelsim_width >> modelsim_height) ||
                modelsim_width != width || modelsim_height != height) {
                throw std::runtime_error("Размеры в файле ModelSim не совпадают с файлом блоков");
            }
        }

        const std::int64_t blocks_x = (std::int64_t(width) + 7) / 8;
        const std::int64_t blocks_y = (std::int64_t(height) + 7) / 8;
        const std::int64_t blocks = blocks_x * blocks_y;
        std::cout << "Изображение " << width << " x " << height << ", блоков " << blocks << "\n";
        for (std::int64_t b = 0; b < blocks; ++b) {
            double block[8][8];
            for (int r = 0; r < 8; ++r) {
                for (int c = 0; c < 8; ++c) {
                    if (!(input_file >> block[r][c]) || !std::isfinite(block[r][c]) ||
                        block[r][c] < -128 || block[r][c] > 127) {
                        throw std::runtime_error("Недопустимый пиксель в блоке " + std::to_string(b + 1));
                    }
                }
            }

            std::cout << "\n===== Блок " << b + 1 << ", ряд " << b / blocks_x
                      << ", столбец " << b % blocks_x << " =====\n";
            compare_block(block, argc == 3 ? &modelsim_file : nullptr, integer_total, floating_total);
        }

        std::string extra;
        if (input_file >> extra) {
            throw std::runtime_error("Лишние данные после последнего входного блока");
        }
        const std::int64_t coefficient_count = blocks * 64;
        if (argc == 3) {
            if (modelsim_file >> extra) {
                throw std::runtime_error("Лишние данные после последнего блока ModelSim");
            }
            std::cout << "\nИтог сравнения ручной целочисленной модели с ModelSim\n"
                      << "Всего совпало " << coefficient_count - integer_total.differences
                      << "/" << coefficient_count << ", расхождений " << integer_total.differences << "\n";
            integer_total.print(coefficient_count);
        }
        std::cout << "\nИтог сравнения ручного преобразования с плавающей точкой с OpenCV\n";
        floating_total.print(coefficient_count);
        return integer_total.differences == 0 ? 0 : 2;
    } catch (const std::exception& error) {
        std::cerr << "Ошибка: " << error.what() << "\n";
        return 1;
    }
}
