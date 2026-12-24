# policies/no_public_ip.py
from checkov.common.models.enums import CheckCategories, CheckResult
from checkov.terraform.checks.resource.base_resource_check import BaseResourceCheck

class NoPublicIP(BaseResourceCheck):
    def __init__(self):
        name = "No public IP for compute instances"
        id = "CKV2_CUSTOM_1"
        supported_resources = ["yandex_compute_instance"]
        categories = [CheckCategories.NETWORKING]
        super().__init__(name=name, id=id, categories=categories,
                         supported_resources=supported_resources)

    def scan_resource_conf(self, conf):
        if "network_interface" in conf:
            for nic in conf["network_interface"]:
                if True in nic.get("nat", []):
                    return CheckResult.FAILED
        return CheckResult.PASSED

check = NoPublicIP()
