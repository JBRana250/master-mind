class_name SynergyCalculator
extends RefCounted
## Compatibility shim forwarding to SynergyEvaluator.


static func evaluate(deployed_units: Array[BaseUnit], synergy_defs: Array) -> Dictionary:
	return SynergyEvaluator.evaluate(deployed_units, synergy_defs)
