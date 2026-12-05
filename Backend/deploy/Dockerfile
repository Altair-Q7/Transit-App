FROM frappe/erpnext:v16.50.0
# The application is versioned with the server image; site data lives in volumes.
COPY --chown=frappe:root frappe-bench-app/sarathy /home/frappe/frappe-bench/apps/sarathy
ENV PYTHONPATH=/home/frappe/frappe-bench/apps/sarathy
RUN ln -sfn /home/frappe/frappe-bench/apps/sarathy/sarathy/public /home/frappe/frappe-bench/assets/sarathy
RUN /home/frappe/frappe-bench/env/bin/python -c "import sarathy; print('Sarathy', sarathy.__version__)"
