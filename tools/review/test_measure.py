"""Run with python3 tools/review/test_measure.py. No model or display needed."""

import unittest

import numpy as np

from measure import clamps, contour_dimensions, measure, normalize, squared_error


class MeasurementTests(unittest.TestCase):
    def setUp(self):
        self.a = np.array([[1., 3., 0.], [2., -1., 0.], [0., 0., 5.], [-1., 2., 3.]])

    def test_similarity(self):
        rotation = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]])
        moved = (self.a @ rotation) * 7 + [2, 3, 6]
        a, b = normalize(np.stack([self.a, moved]), 53)
        self.assertLess(squared_error(a, b).max(), 1e-20)
        self.assertGreater(squared_error(a, b * [-1, 1, 1]).mean(), 1)

    def test_pair_count_and_region(self):
        heads = np.stack([self.a, self.a.copy(), self.a.copy()])
        heads[1, 0, 0] += 0.1
        heads[2, 1, 1] += 1.0
        points = normalize(heads, 1.0)
        ids = ["a", "b", "c"]
        rows = [{"jaw": 0}] * 3
        regions = {"tip": np.array([True, False, False, False])}
        data = measure(ids, points, rows, regions)
        self.assertEqual(data["pairs"], 3)
        self.assertEqual(data["closest"][0][:2], ["a", "b"])
        self.assertEqual(data["neighbors"]["a"][0], "b")
        # Local alignment of a single vertex would hide its movement.
        self.assertGreater(data["regional_pair_mm"]["tip"]["min"], 0)
        with self.assertRaisesRegex(ValueError, "Repeated face"):
            measure(ids, points[[0, 0, 1]], rows, regions)

    def test_contour_dimensions(self):
        reference = np.array([[-90., -12, 84], [90, -12, 84], [-71, -12, 56],
                              [71, -12, 56], [10, 25, 165], [5, -175, 174]])
        moved = reference.copy()
        moved[0, 0] -= 4
        moved[4, 2] += 8
        result = contour_dimensions(np.stack([reference, moved]) / 1000, reference)
        np.testing.assert_allclose(result["ear_projection"], [19, 21])
        np.testing.assert_allclose(result["skull_depth"], [165, 173])
        with self.assertRaisesRegex(ValueError, "Missing contour landmarks"):
            contour_dimensions(np.array([reference]) / 1000, reference / 1000)

    def test_slider_limits(self):
        controls = [{"jaw": value} for value in (-2.099999, 0.0, 2.09, 2.1)]
        self.assertEqual(clamps(controls)["jaw"], {"low": 1, "high": 1})
        with self.assertRaises(ValueError):
            clamps([{"jaw": float("nan")}])


if __name__ == "__main__":
    unittest.main()
