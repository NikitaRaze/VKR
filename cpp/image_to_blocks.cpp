#include <algorithm>
#include <fstream>
#include <iostream>
#include <string>

#include <opencv2/imgcodecs.hpp>

int main(int argc, char* argv[]) {
    if (argc < 2 || argc > 3) {
        std::cerr << "Usage: image_to_blocks.exe <image> [prefix]\n";
        return 1;
    }

    cv::Mat image;
    try {
        image = cv::imread(argv[1], cv::IMREAD_GRAYSCALE);
    } catch (const cv::Exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
    if (image.empty()) {
        std::cerr << "Cannot read image: " << argv[1] << '\n';
        return 1;
    }

    const std::string prefix = argc == 3 ? argv[2] : "image";
    const std::string output_path = prefix + "_input.txt";
    std::ofstream output(output_path);
    if (!output) {
        std::cerr << "Cannot create " << output_path << '\n';
        return 1;
    }

    constexpr int block_size = 8;
    const int blocks_x = (image.cols - 1) / block_size + 1;
    const int blocks_y = (image.rows - 1) / block_size + 1;
    output << image.cols << ' ' << image.rows << '\n';
    for (int by = 0; by < blocks_y; ++by) {
        for (int bx = 0; bx < blocks_x; ++bx) {
            for (int row = 0; row < block_size; ++row) {
                const int y = std::min(by * block_size + row, image.rows - 1);
                const auto* pixels = image.ptr<unsigned char>(y);
                for (int col = 0; col < block_size; ++col) {
                    const int x = std::min(bx * block_size + col, image.cols - 1);
                    output << pixels[x] - 128 << (col == block_size - 1 ? '\n' : ' ');
                }
            }
        }
    }

    output.close();
    if (!output) {
        std::cerr << "Cannot write " << output_path << '\n';
        return 1;
    }

    std::cout << image.cols << 'x' << image.rows << ", " << blocks_x << " x "
              << blocks_y << " blocks saved to " << output_path << '\n';
    return 0;
}
