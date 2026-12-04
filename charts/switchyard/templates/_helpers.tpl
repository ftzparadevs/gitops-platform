{{- define "switchyard.labels" -}}
app.kubernetes.io/name: switchyard
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "switchyard.selector" -}}
app.kubernetes.io/name: switchyard
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "switchyard.configBody" -}}
{{ .Files.Get "files/config.yaml.tpl" | replace "__ROUTE__" (ternary "[{target: broken/model-a}]" "[{target: primary/model-a}, {target: backup/model-b}]" .Values.simulateBadRelease) | replace "__CACHE_TTL__" .Values.cacheTTL }}
{{- end }}

{{- define "switchyard.configHash" -}}
{{ include "switchyard.configBody" . | sha256sum | trunc 10 }}
{{- end }}
