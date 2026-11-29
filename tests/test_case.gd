## Testlerin taban sınıfı. Her test metodu `test_` ile başlar, `-> bool` döner ve
## son satırı `return true` olur; böylece yarıda çalışma hatasıyla kesilen test
## (çağırana null döner) başarısız sayılır.
class_name TestCase
extends RefCounted

var passed := 0
var failed := 0
var current_test := ""


func assert_eq(actual: Variant, expected: Variant, label: String = "") -> void:
	if typeof(actual) == typeof(expected) and actual == expected:
		passed += 1
	else:
		_fail("%s: beklenen %s (%s), gelen %s (%s)" % [
			label, expected, type_string(typeof(expected)), actual, type_string(typeof(actual))])


func assert_true(cond: bool, label: String = "") -> void:
	if cond:
		passed += 1
	else:
		_fail("%s: true bekleniyordu" % label)


func assert_false(cond: bool, label: String = "") -> void:
	assert_true(not cond, label)


func assert_near(actual: float, expected: float, eps: float, label: String = "") -> void:
	if absf(actual - expected) <= eps:
		passed += 1
	else:
		_fail("%s: beklenen %f ± %f, gelen %f" % [label, expected, eps, actual])


func _fail(msg: String) -> void:
	failed += 1
	push_error("FAIL [%s] %s" % [current_test, msg])
