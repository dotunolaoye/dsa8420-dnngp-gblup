FROM continuumio/miniconda3:24.7.1-0

WORKDIR /app

COPY Scripts/environment-Linux.yaml .
RUN conda env create -f environment-Linux.yaml && conda clean -afy

COPY requirements.txt ./
RUN /opt/conda/envs/DNNGP3/bin/pip install -r requirements.txt
RUN echo "conda activate DNNGP3" >> ~/.bashrc

COPY . .

CMD ["conda", "run", "-n", "DNNGP3", "python", "Scripts/dnngp_runner.py", "--batch_size", "28", "--lr", "0.001", \
 "--epoch", "100", "--dropout1", "0.5", "--dropout2", "0.3", "--patience", "5", "--seed", "123", "--cv", "10", "--part", \
 "1", "--earlystopping", "10", "--snp", "Input_files/wheat599_pc95.pkl", "--pheno", "Input_files/wheat1.tsv", "--output", "Output_files/"]
